import 'package:cloud_firestore/cloud_firestore.dart';

class BookingEvent {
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

  factory BookingEvent.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAtTs = data['createdAt'];
    final rawSeats = (data['seatNumbers'] as List<dynamic>?) ?? const [];
    final seats = rawSeats
        .whereType<num>()
        .map((n) => n.toInt())
        .toList()
      ..sort();

    return BookingEvent(
      id: doc.id,
      showId: (data['showId'] as String?) ?? '',
      showTitle: (data['showTitle'] as String?) ?? '',
      slotId: (data['slotId'] as String?) ?? '',
      slotLabel: (data['slotLabel'] as String?) ?? '',
      customerId: (data['customerId'] as String?) ?? '',
      customerName: (data['customerName'] as String?) ?? 'Customer',
      customerEmail: (data['customerEmail'] as String?) ?? '',
      seatNumbers: List<int>.unmodifiable(seats),
      newlyBookedCount:
          (data['newlyBookedCount'] as num?)?.toInt() ?? seats.length,
      slotBookedCount: (data['slotBookedCount'] as num?)?.toInt() ?? 0,
      showTotalBookedCount:
          (data['showTotalBookedCount'] as num?)?.toInt() ?? 0,
      createdAt:
          createdAtTs is Timestamp ? createdAtTs.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore({bool useServerTimestamp = true}) {
    return {
      'showId': showId,
      'showTitle': showTitle,
      'slotId': slotId,
      'slotLabel': slotLabel,
      'customerId': customerId,
      'customerName': customerName,
      'customerEmail': customerEmail,
      'seatNumbers': seatNumbers,
      'newlyBookedCount': newlyBookedCount,
      'slotBookedCount': slotBookedCount,
      'showTotalBookedCount': showTotalBookedCount,
      'createdAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt),
    };
  }
}
