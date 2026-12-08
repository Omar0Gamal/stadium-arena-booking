import 'package:equatable/equatable.dart';

import 'time_slot_model.dart';

class ShowModel extends Equatable {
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

  ShowModel copyWith({
    String? id,
    String? title,
    String? description,
    String? imageBase64,
    DateTime? showDate,
    int? seatsPerSlot,
    int? slotCount,
    List<SlotPreview>? slotPreviews,
    int? totalBookedSeats,
    DateTime? createdAt,
  }) {
    return ShowModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      imageBase64: imageBase64 ?? this.imageBase64,
      showDate: showDate ?? this.showDate,
      seatsPerSlot: seatsPerSlot ?? this.seatsPerSlot,
      slotCount: slotCount ?? this.slotCount,
      slotPreviews: slotPreviews ?? this.slotPreviews,
      totalBookedSeats: totalBookedSeats ?? this.totalBookedSeats,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        imageBase64,
        showDate,
        seatsPerSlot,
        slotCount,
        slotPreviews,
        totalBookedSeats,
        createdAt,
      ];
}
