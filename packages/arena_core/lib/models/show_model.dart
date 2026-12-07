import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/arena_constants.dart';
import 'time_slot_model.dart';

class ShowModel {
  const ShowModel({
    required this.id,
    required this.title,
    required this.description,
    required this.imageBase64,
    required this.showDate,
    required this.seatsPerSlot,
    required this.slotCount,
    required this.slotPreviews,
    required this.totalBookedSeats,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final String imageBase64;
  final DateTime showDate;
  final int seatsPerSlot;
  final int slotCount;
  final List<SlotPreview> slotPreviews;
  final int totalBookedSeats;
  final DateTime createdAt;

  int get totalCapacity => slotCount * seatsPerSlot;

  factory ShowModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final showDateTs = data['showDate'];
    final createdAtTs = data['createdAt'];
    final rawPreviews = (data['slotPreviews'] as List<dynamic>?) ?? const [];

    return ShowModel(
      id: doc.id,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      imageBase64: (data['imageBase64'] as String?) ?? '',
      showDate: showDateTs is Timestamp ? showDateTs.toDate() : DateTime.now(),
      seatsPerSlot:
          (data['seatsPerSlot'] as num?)?.toInt() ?? ArenaConstants.totalSeats,
      slotCount: (data['slotCount'] as num?)?.toInt() ?? rawPreviews.length,
      slotPreviews: rawPreviews
          .whereType<Map<String, dynamic>>()
          .map(SlotPreview.fromMap)
          .toList(growable: false),
      totalBookedSeats: (data['totalBookedSeats'] as num?)?.toInt() ?? 0,
      createdAt:
          createdAtTs is Timestamp ? createdAtTs.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore({bool useServerTimestamp = false}) {
    return {
      'title': title,
      'titleLowercase': title.toLowerCase(),
      'description': description,
      'imageBase64': imageBase64,
      'showDate': Timestamp.fromDate(showDate),
      'seatsPerSlot': seatsPerSlot,
      'slotCount': slotCount,
      'slotPreviews': slotPreviews.map((s) => s.toMap()).toList(),
      'totalBookedSeats': totalBookedSeats,
      'createdAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt),
    };
  }
}
