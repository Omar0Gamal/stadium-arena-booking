import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/arena_constants.dart';
import 'seat_booking.dart';

class TimeSlotInput {
  const TimeSlotInput({
    required this.label,
    required this.time24h,
  });

  final String label;
  final String time24h;
}

class SlotPreview {
  const SlotPreview({
    required this.slotId,
    required this.label,
    required this.time24h,
  });

  final String slotId;
  final String label;
  final String time24h;

  factory SlotPreview.fromMap(Map<String, dynamic> map) {
    return SlotPreview(
      slotId: (map['slotId'] as String?) ?? '',
      label: (map['label'] as String?) ?? '',
      time24h: (map['time24h'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'slotId': slotId,
      'label': label,
      'time24h': time24h,
    };
  }
}

class TimeSlotModel {
  const TimeSlotModel({
    required this.id,
    required this.label,
    required this.time24h,
    required this.sortOrder,
    required this.totalSeats,
    required this.bookedCount,
    required this.seats,
  });

  final String id;
  final String label;
  final String time24h;
  final int sortOrder;
  final int totalSeats;
  final int bookedCount;
  final Map<int, SeatBooking> seats;

  int get availableCount => (totalSeats - bookedCount).clamp(0, totalSeats);

  bool get isSoldOut => availableCount == 0;

  bool isSeatBooked(int seatNumber) => seats.containsKey(seatNumber);

  bool isSeatBookedBy(int seatNumber, String userId) =>
      seats[seatNumber]?.userId == userId;

  List<int> get sortedBookedSeats => seats.keys.toList()..sort();

  factory TimeSlotModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawSeats = (data['seats'] as Map<String, dynamic>?) ?? const {};
    final parsedSeats = <int, SeatBooking>{};

    for (final entry in rawSeats.entries) {
      final seatNum = int.tryParse(entry.key);
      if (seatNum != null && entry.value is Map<String, dynamic>) {
        parsedSeats[seatNum] =
            SeatBooking.fromMap(entry.value as Map<String, dynamic>);
      }
    }

    return TimeSlotModel(
      id: doc.id,
      label: (data['label'] as String?) ?? '',
      time24h: (data['time24h'] as String?) ?? '',
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
      totalSeats:
          (data['totalSeats'] as num?)?.toInt() ?? ArenaConstants.totalSeats,
      bookedCount: (data['bookedCount'] as num?)?.toInt() ?? parsedSeats.length,
      seats: Map<int, SeatBooking>.unmodifiable(parsedSeats),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'label': label,
      'time24h': time24h,
      'sortOrder': sortOrder,
      'totalSeats': totalSeats,
      'bookedCount': bookedCount,
      'seats': {
        for (final entry in seats.entries)
          entry.key.toString(): entry.value.toMap(),
      },
    };
  }
}
