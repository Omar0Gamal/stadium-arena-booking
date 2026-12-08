import 'dart:collection';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/arena_constants.dart';
import '../exceptions/booking_exceptions.dart';
import '../mappers/show_mapper.dart';
import '../mappers/time_slot_mapper.dart';
import '../models/document_delta.dart';
import '../models/show_model.dart';
import '../models/time_slot_model.dart';
import 'firestore_delta_stream.dart';

class ShowRepository {
  ShowRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static const int _maxCachedImages = 64;

  final FirebaseFirestore _firestore;
  final LinkedHashMap<String, String> _imageCache =
      LinkedHashMap<String, String>();
  final Map<String, Future<String?>> _inFlightImageLoads =
      <String, Future<String?>>{};

  CollectionReference<Map<String, dynamic>> get _showsCol =>
      _firestore.collection('shows');

  CollectionReference<Map<String, dynamic>> get _showImagesCol =>
      _firestore.collection('show_images');

  Stream<List<DocumentDelta<ShowModel>>> watchShows({
    void Function()? onInitialEmpty,
  }) {
    return watchFirestoreQueryDeltas<ShowModel>(
      _showsCol.orderBy('createdAt', descending: true),
      _mapShowAndSeedImageCache,
      onInitialEmpty: onInitialEmpty,
    );
  }

  Stream<ShowModel?> watchShow(String showId) {
    return _showsCol
        .doc(showId)
        .snapshots()
        .map((doc) {
          if (!doc.exists) return null;
          return _mapShowAndSeedImageCache(doc);
        })
        .distinct();
  }

  Stream<List<DocumentDelta<TimeSlotModel>>> watchSlots(
    String showId, {
    void Function()? onInitialEmpty,
  }) {
    return watchFirestoreQueryDeltas<TimeSlotModel>(
      _showsCol.doc(showId).collection('slots').orderBy('sortOrder'),
      TimeSlotMapper.fromSnapshot,
      onInitialEmpty: onInitialEmpty,
    );
  }

  Stream<TimeSlotModel?> watchSlot(String showId, String slotId) {
    return _showsCol
        .doc(showId)
        .collection('slots')
        .doc(slotId)
        .snapshots()
        .map((doc) {
          if (!doc.exists) return null;
          return TimeSlotMapper.fromSnapshot(doc);
        })
        .distinct();
  }

  String? getCachedShowImage(String showId) => _imageCache[showId];

  /// Lazily loads a show's cover image from `show_images/{showId}` and caches
  /// it in memory. Falls back to [inlineFallback] for legacy documents that
  /// already embed `imageBase64` directly on `shows/{showId}`.
  Future<String?> fetchShowImage(
    String showId, {
    String? inlineFallback,
  }) async {
    if (inlineFallback != null && inlineFallback.isNotEmpty) {
      _putImageInCache(showId, inlineFallback);
      return inlineFallback;
    }

    final cached = _imageCache[showId];
    if (cached != null) return cached;

    final existing = _inFlightImageLoads[showId];
    if (existing != null) return existing;

    final loadFuture = _loadImageFromFirestore(showId);
    _inFlightImageLoads[showId] = loadFuture;
    try {
      return await loadFuture;
    } finally {
      _inFlightImageLoads.remove(showId);
    }
  }

  Future<String?> _loadImageFromFirestore(String showId) async {
    final doc = await _showImagesCol.doc(showId).get();
    if (!doc.exists) return null;
    final encoded = (doc.data()?['imageBase64'] as String?) ?? '';
    if (encoded.isEmpty) return null;
    _putImageInCache(showId, encoded);
    return encoded;
  }

  ShowModel _mapShowAndSeedImageCache(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final show = ShowMapper.fromSnapshot(doc);
    if (show.imageBase64.isNotEmpty) {
      _putImageInCache(show.id, show.imageBase64);
    }
    return show;
  }

  void _putImageInCache(String showId, String imageBase64) {
    _imageCache.remove(showId);
    _imageCache[showId] = imageBase64;
    while (_imageCache.length > _maxCachedImages) {
      _imageCache.remove(_imageCache.keys.first);
    }
  }

  Future<String> createShow({
    required String title,
    required String description,
    required String imageBase64,
    required DateTime showDate,
    required List<TimeSlotInput> slots,
  }) async {
    final trimmedTitle = title.trim();
    final trimmedDescription = description.trim();

    if (trimmedTitle.isEmpty) {
      throw const ArenaValidationException('Show title is required.');
    }
    if (trimmedDescription.isEmpty) {
      throw const ArenaValidationException('Show description is required.');
    }
    if (imageBase64.isEmpty) {
      throw const ArenaValidationException('Please pick a cover image.');
    }
    if (slots.length < ArenaConstants.minTimeSlots ||
        slots.length > ArenaConstants.maxTimeSlots) {
      throw const ArenaValidationException(
        'A show must have between ${ArenaConstants.minTimeSlots} '
        'and ${ArenaConstants.maxTimeSlots} daily time slots.',
      );
    }

    final sortedSlots = [...slots]
      ..sort((a, b) => a.time24h.compareTo(b.time24h));

    final showRef = _showsCol.doc();
    final batch = _firestore.batch();
    final previews = <SlotPreview>[];

    for (var i = 0; i < sortedSlots.length; i++) {
      final slotInput = sortedSlots[i];
      final slotId = 'slot_$i';
      final slotRef = showRef.collection('slots').doc(slotId);

      previews.add(
        SlotPreview(
          slotId: slotId,
          label: slotInput.label.trim(),
          time24h: slotInput.time24h,
        ),
      );

      final slotModel = TimeSlotModel(
        id: slotId,
        label: slotInput.label.trim(),
        time24h: slotInput.time24h,
        sortOrder: i,
        totalSeats: ArenaConstants.totalSeats,
        bookedCount: 0,
        seats: const {},
      );
      batch.set(slotRef, TimeSlotMapper.toFirestore(slotModel));
    }

    final showModel = ShowModel(
      id: showRef.id,
      title: trimmedTitle,
      description: trimmedDescription,
      imageBase64: '',
      showDate: DateTime(showDate.year, showDate.month, showDate.day),
      seatsPerSlot: ArenaConstants.totalSeats,
      slotCount: sortedSlots.length,
      slotPreviews: previews,
      totalBookedSeats: 0,
      createdAt: DateTime.now(),
    );

    batch.set(
      showRef,
      ShowMapper.toFirestore(
        showModel,
        useServerTimestamp: true,
        includeInlineImage: false,
      ),
    );
    batch.set(
      _showImagesCol.doc(showRef.id),
      {
        'imageBase64': imageBase64,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );

    await batch.commit();
    _putImageInCache(showRef.id, imageBase64);
    return showRef.id;
  }

  Future<void> deleteShow(String showId) async {
    final showRef = _showsCol.doc(showId);
    final slotsSnap = await showRef.collection('slots').get();

    final batch = _firestore.batch();
    for (final slotDoc in slotsSnap.docs) {
      batch.delete(slotDoc.reference);
    }
    batch.delete(showRef);
    batch.delete(_showImagesCol.doc(showId));
    await batch.commit();
    _imageCache.remove(showId);
  }
}
