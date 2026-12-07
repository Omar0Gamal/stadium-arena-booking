import 'package:cloud_firestore/cloud_firestore.dart';

class SeatBooking {
  const SeatBooking({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.bookedAt,
  });

  final String userId;
  final String userName;
  final String userEmail;
  final DateTime bookedAt;

  factory SeatBooking.fromMap(Map<String, dynamic> map) {
    final ts = map['bookedAt'];
    return SeatBooking(
      userId: (map['userId'] as String?) ?? '',
      userName: (map['userName'] as String?) ?? 'Customer',
      userEmail: (map['userEmail'] as String?) ?? '',
      bookedAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'userEmail': userEmail,
      'bookedAt': Timestamp.fromDate(bookedAt),
    };
  }
}
