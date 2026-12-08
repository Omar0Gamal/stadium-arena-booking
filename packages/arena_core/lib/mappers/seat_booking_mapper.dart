import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/seat_booking.dart';
import 'firestore_timestamp_utils.dart';

class SeatBookingMapper {
  const SeatBookingMapper._();

  static SeatBooking fromMap(Map<String, dynamic> map) {
    return SeatBooking(
      userId: (map['userId'] as String?) ?? '',
      userName: (map['userName'] as String?) ?? 'Customer',
      userEmail: (map['userEmail'] as String?) ?? '',
      bookedAt: parseFirestoreTimestamp(map['bookedAt']),
    );
  }

  static Map<String, dynamic> toMap(SeatBooking booking) {
    return {
      'userId': booking.userId,
      'userName': booking.userName,
      'userEmail': booking.userEmail,
      'bookedAt': Timestamp.fromDate(booking.bookedAt),
    };
  }
}
