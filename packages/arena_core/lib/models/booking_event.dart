import 'package:equatable/equatable.dart';

class BookingEvent extends Equatable {
  const BookingEvent({
    required this.id,
    required this.showId,
    required this.showTitle,
    required this.slotId,
    required this.slotLabel,
    required this.customerId,
    required this.customerName,
    required this.customerEmail,
    required this.seatNumbers,
    required this.newlyBookedCount,
    required this.slotBookedCount,
    required this.showTotalBookedCount,
    required this.createdAt,
  });

  final String id;
  final String showId;
  final String showTitle;
  final String slotId;
  final String slotLabel;
  final String customerId;
  final String customerName;
  final String customerEmail;
  final List<int> seatNumbers;
  final int newlyBookedCount;
  final int slotBookedCount;
  final int showTotalBookedCount;
  final DateTime createdAt;

  String get formattedSeats => seatNumbers.map((s) => '#$s').join(', ');

  String get notificationTitle => 'New booking: $showTitle';

  String get notificationBody {
    final unit = newlyBookedCount == 1 ? 'seat' : 'seats';
    return '$newlyBookedCount $unit ($formattedSeats) for $slotLabel. '
        'Session total: $slotBookedCount/47 (Show total: $showTotalBookedCount)';
  }

  @override
  List<Object?> get props => [
        id,
        showId,
        showTitle,
        slotId,
        slotLabel,
        customerId,
        customerName,
        customerEmail,
        seatNumbers,
        newlyBookedCount,
        slotBookedCount,
        showTotalBookedCount,
        createdAt,
      ];
}
