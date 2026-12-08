import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/arena_constants.dart';
import '../models/seat_booking.dart';
import '../models/time_slot_model.dart';
import 'seat_booking_mapper.dart';

class SlotPreviewMapper {
  const SlotPreviewMapper._();

  static SlotPreview fromMap(Map<String, dynamic> map) {
    return SlotPreview(
      slotId: (map['slotId'] as String?) ?? '',
      label: (map['label'] as String?) ?? '',
      time24h: (map['time24h'] as String?) ?? '',
    );
  }

  static Map<String, dynamic> toMap(SlotPreview preview) {
    return {
      'slotId': preview.slotId,
      'label': preview.label,
      'time24h': preview.time24h,
    };
  }
}

class TimeSlotMapper {
  const TimeSlotMapper._();

  static TimeSlotModel fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawSeats = (data['seats'] as Map<String, dynamic>?) ?? const {};
    final parsedSeats = <int, SeatBooking>{};

    for (final entry in rawSeats.entries) {
      final seatNum = int.tryParse(entry.key);
      if (seatNum != null && entry.value is Map<String, dynamic>) {
        parsedSeats[seatNum] =
            SeatBookingMapper.fromMap(entry.value as Map<String, dynamic>);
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

  static Map<String, dynamic> toFirestore(TimeSlotModel slot) {
    return {
      'label': slot.label,
      'time24h': slot.time24h,
      'sortOrder': slot.sortOrder,
      'totalSeats': slot.totalSeats,
      'bookedCount': slot.bookedCount,
      'seats': {
        for (final entry in slot.seats.entries)
          entry.key.toString(): SeatBookingMapper.toMap(entry.value),
      },
    };
  }
}
