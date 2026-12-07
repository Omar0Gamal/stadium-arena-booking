import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/arena_constants.dart';
import '../exceptions/booking_exceptions.dart';
import '../models/show_model.dart';
import '../models/time_slot_model.dart';

class ShowRepository {
  ShowRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _showsCol =>
      _firestore.collection('shows');

  Stream<List<ShowModel>> watchShows() {
    return _showsCol
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(ShowModel.fromFirestore).toList());
  }

  Stream<ShowModel?> watchShow(String showId) {
    return _showsCol.doc(showId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return ShowModel.fromFirestore(doc);
    });
  }

  Stream<List<TimeSlotModel>> watchSlots(String showId) {
    return _showsCol
        .doc(showId)
        .collection('slots')
        .orderBy('sortOrder')
        .snapshots()
        .map((snap) => snap.docs.map(TimeSlotModel.fromFirestore).toList());
  }

  Stream<TimeSlotModel?> watchSlot(String showId, String slotId) {
    return _showsCol
        .doc(showId)
        .collection('slots')
        .doc(slotId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return null;
      return TimeSlotModel.fromFirestore(doc);
    });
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
      batch.set(slotRef, slotModel.toFirestore());
    }

    final showModel = ShowModel(
      id: showRef.id,
      title: trimmedTitle,
      description: trimmedDescription,
      imageBase64: imageBase64,
      showDate: DateTime(showDate.year, showDate.month, showDate.day),
      seatsPerSlot: ArenaConstants.totalSeats,
      slotCount: sortedSlots.length,
      slotPreviews: previews,
      totalBookedSeats: 0,
      createdAt: DateTime.now(),
    );

    batch.set(showRef, showModel.toFirestore(useServerTimestamp: true));
    await batch.commit();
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
    await batch.commit();
  }
}
