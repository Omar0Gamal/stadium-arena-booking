import 'package:equatable/equatable.dart';

class SeatBooking extends Equatable {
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

  @override
  List<Object?> get props => [userId, userName, userEmail, bookedAt];
}
