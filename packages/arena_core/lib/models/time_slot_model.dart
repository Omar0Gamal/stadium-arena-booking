import 'package:equatable/equatable.dart';

import 'seat_booking.dart';

class TimeSlotInput extends Equatable {
  const TimeSlotInput({
    required this.label,
    required this.time24h,
  });

  final String label;
  final String time24h;

  @override
  List<Object?> get props => [label, time24h];
}

class SlotPreview extends Equatable {
  const SlotPreview({
    required this.slotId,
    required this.label,
    required this.time24h,
  });

  final String slotId;
  final String label;
  final String time24h;

  @override
  List<Object?> get props => [slotId, label, time24h];
}

class TimeSlotModel extends Equatable {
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

  @override
  List<Object?> get props => [
        id,
        label,
        time24h,
        sortOrder,
        totalSeats,
        bookedCount,
        seats,
      ];
}
