import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/booking_event.dart';
import 'firestore_timestamp_utils.dart';

class BookingEventMapper {
  const BookingEventMapper._();

  static BookingEvent fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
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
      createdAt: parseFirestoreTimestamp(data['createdAt']),
    );
  }

  static Map<String, dynamic> toFirestore(
    BookingEvent event, {
    bool useServerTimestamp = true,
  }) {
    return {
      'showId': event.showId,
      'showTitle': event.showTitle,
      'slotId': event.slotId,
      'slotLabel': event.slotLabel,
      'customerId': event.customerId,
      'customerName': event.customerName,
      'customerEmail': event.customerEmail,
      'seatNumbers': event.seatNumbers,
      'newlyBookedCount': event.newlyBookedCount,
      'slotBookedCount': event.slotBookedCount,
      'showTotalBookedCount': event.showTotalBookedCount,
      'createdAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(event.createdAt),
    };
  }
}
