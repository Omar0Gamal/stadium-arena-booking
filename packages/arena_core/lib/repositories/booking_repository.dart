import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/arena_constants.dart';
import '../exceptions/booking_exceptions.dart';
import '../mappers/booking_event_mapper.dart';
import '../mappers/seat_booking_mapper.dart';
import '../mappers/show_mapper.dart';
import '../mappers/time_slot_mapper.dart';
import '../models/app_user.dart';
import '../models/booking_event.dart';
import '../models/document_delta.dart';
import '../models/seat_booking.dart';
import 'firestore_delta_stream.dart';

class BookingRepository {
  BookingRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _showsCol =>
      _firestore.collection('shows');

  CollectionReference<Map<String, dynamic>> get _eventsCol =>
      _firestore.collection('booking_events');

  Future<BookingEvent> bookSeats({
    required String showId,
    required String slotId,
    required List<int> seatNumbers,
    required AppUser customer,
  }) async {
    final uniqueSeats = seatNumbers.toSet().toList()..sort();
    if (uniqueSeats.isEmpty) {
      throw const ArenaValidationException('Select at least one seat.');
    }
    if (uniqueSeats.any((s) => !ArenaSeatLayout.isValidSeat(s))) {
      throw const ArenaValidationException(
        'Seat numbers must be between 1 and 47.',
      );
    }

    return _firestore.runTransaction<BookingEvent>((tx) async {
      final showRef = _showsCol.doc(showId);
      final slotRef = showRef.collection('slots').doc(slotId);

      final showSnap = await tx.get(showRef);
      final slotSnap = await tx.get(slotRef);

      if (!showSnap.exists || !slotSnap.exists) {
        throw const ShowOrSlotNotFoundException();
      }

      final show = ShowMapper.fromSnapshot(showSnap);
      final slot = TimeSlotMapper.fromSnapshot(slotSnap);

      final conflicts =
          uniqueSeats.where(slot.seats.containsKey).toList(growable: false);
      if (conflicts.isNotEmpty) {
        throw SeatAlreadyBookedException(conflicts);
      }

      final now = DateTime.now();
      final updatedSeats = Map<String, dynamic>.from(
        (slotSnap.data()?['seats'] as Map<String, dynamic>?) ?? const {},
      );

      final displayName =
          customer.name.isEmpty ? customer.email : customer.name;
      for (final seat in uniqueSeats) {
        updatedSeats[seat.toString()] = SeatBookingMapper.toMap(
          SeatBooking(
            userId: customer.uid,
            userName: displayName,
            userEmail: customer.email,
            bookedAt: now,
          ),
        );
      }

      final newSlotBookedCount = updatedSeats.length;
      final newShowTotalBookedCount =
          show.totalBookedSeats + uniqueSeats.length;

      tx.update(slotRef, {
        'seats': updatedSeats,
        'bookedCount': newSlotBookedCount,
      });

      tx.update(showRef, {
        'totalBookedSeats': newShowTotalBookedCount,
      });

      final eventRef = _eventsCol.doc();
      final event = BookingEvent(
        id: eventRef.id,
        showId: showId,
        showTitle: show.title,
        slotId: slotId,
        slotLabel: slot.label,
        customerId: customer.uid,
        customerName: displayName,
        customerEmail: customer.email,
        seatNumbers: List<int>.unmodifiable(uniqueSeats),
        newlyBookedCount: uniqueSeats.length,
        slotBookedCount: newSlotBookedCount,
        showTotalBookedCount: newShowTotalBookedCount,
        createdAt: now,
      );

      tx.set(
        eventRef,
        BookingEventMapper.toFirestore(event, useServerTimestamp: true),
      );
      return event;
    });
  }

  Stream<List<DocumentDelta<BookingEvent>>> watchBookingEvents({
    int limit = 50,
    void Function()? onInitialEmpty,
  }) {
    return watchFirestoreQueryDeltas<BookingEvent>(
      _eventsCol.orderBy('createdAt', descending: true).limit(limit),
      BookingEventMapper.fromSnapshot,
      onInitialEmpty: onInitialEmpty,
    );
  }

  Stream<List<DocumentDelta<BookingEvent>>> watchUserBookings(
    String userId, {
    int limit = 50,
    void Function()? onInitialEmpty,
  }) {
    return watchFirestoreQueryDeltas<BookingEvent>(
      _eventsCol
          .where('customerId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(limit),
      BookingEventMapper.fromSnapshot,
      onInitialEmpty: onInitialEmpty,
    );
  }
}
