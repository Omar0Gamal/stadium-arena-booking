import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/arena_constants.dart';
import '../models/show_model.dart';
import 'firestore_timestamp_utils.dart';
import 'time_slot_mapper.dart';

class ShowMapper {
  const ShowMapper._();

  static ShowModel fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawPreviews = (data['slotPreviews'] as List<dynamic>?) ?? const [];

    return ShowModel(
      id: doc.id,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      imageBase64: (data['imageBase64'] as String?) ?? '',
      showDate: parseFirestoreTimestamp(data['showDate']),
      seatsPerSlot:
          (data['seatsPerSlot'] as num?)?.toInt() ?? ArenaConstants.totalSeats,
      slotCount: (data['slotCount'] as num?)?.toInt() ?? rawPreviews.length,
      slotPreviews: rawPreviews
          .whereType<Map<String, dynamic>>()
          .map(SlotPreviewMapper.fromMap)
          .toList(growable: false),
      totalBookedSeats: (data['totalBookedSeats'] as num?)?.toInt() ?? 0,
      createdAt: parseFirestoreTimestamp(data['createdAt']),
    );
  }

  static Map<String, dynamic> toFirestore(
    ShowModel show, {
    bool useServerTimestamp = false,
    bool includeInlineImage = false,
  }) {
    return {
      'title': show.title,
      'titleLowercase': show.title.toLowerCase(),
      'description': show.description,
      'imageBase64': includeInlineImage ? show.imageBase64 : '',
      'showDate': Timestamp.fromDate(show.showDate),
      'seatsPerSlot': show.seatsPerSlot,
      'slotCount': show.slotCount,
      'slotPreviews':
          show.slotPreviews.map(SlotPreviewMapper.toMap).toList(growable: false),
      'totalBookedSeats': show.totalBookedSeats,
      'createdAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(show.createdAt),
    };
  }
}
