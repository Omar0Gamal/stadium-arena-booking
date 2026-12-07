import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/arena_constants.dart';
import '../exceptions/booking_exceptions.dart';
import '../models/app_user.dart';
import '../models/booking_event.dart';
import '../models/seat_booking.dart';
import '../models/show_model.dart';
import '../models/time_slot_model.dart';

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
      throw const ArenaValidationException('Seat numbers must be between 1 and 47.');
    }

    return _firestore.runTransaction<BookingEvent>((tx) async {
      final showRef = _showsCol.doc(showId);
      final slotRef = showRef.collection('slots').doc(slotId);

      final showSnap = await tx.get(showRef);
      final slotSnap = await tx.get(slotRef);

      if (!showSnap.exists || !slotSnap.exists) {
        throw const ShowOrSlotNotFoundException();
      }

      final show = ShowModel.fromFirestore(showSnap);
      final slot = TimeSlotModel.fromFirestore(slotSnap);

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
        updatedSeats[seat.toString()] = SeatBooking(
          userId: customer.uid,
          userName: displayName,
          userEmail: customer.email,
          bookedAt: now,
        ).toMap();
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
        seatNumbers: uniqueSeats,
        newlyBookedCount: uniqueSeats.length,
        slotBookedCount: newSlotBookedCount,
        showTotalBookedCount: newShowTotalBookedCount,
        createdAt: now,
      );

      tx.set(eventRef, event.toFirestore(useServerTimestamp: true));
      return event;
    });
  }

  Stream<List<BookingEvent>> watchBookingEvents({int limit = 50}) {
    return _eventsCol
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(BookingEvent.fromFirestore).toList());
  }

  // Sorted client-side to avoid requiring a composite index on (customerId, createdAt).
  Stream<List<BookingEvent>> watchUserBookings(String userId) {
    return _eventsCol
        .where('customerId', isEqualTo: userId)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(BookingEvent.fromFirestore).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // Seeds seen IDs from the initial snapshot so opening the app does not replay old alerts.
  Stream<BookingEvent> watchIncomingBookingEvents() {
    late final StreamController<BookingEvent> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;
    final seenIds = <String>{};
    var initialized = false;

    controller = StreamController<BookingEvent>(
      onListen: () {
        sub = _eventsCol
            .orderBy('createdAt', descending: true)
            .limit(25)
            .snapshots()
            .listen(
          (snapshot) {
            if (!initialized) {
              for (final doc in snapshot.docs) {
                seenIds.add(doc.id);
              }
              initialized = true;
              return;
            }

            for (final change in snapshot.docChanges) {
              if (change.type == DocumentChangeType.added &&
                  !seenIds.contains(change.doc.id)) {
                seenIds.add(change.doc.id);
                controller.add(BookingEvent.fromFirestore(change.doc));
              }
            }
          },
          onError: controller.addError,
        );
      },
      onCancel: () async {
        await sub?.cancel();
      },
    );

    return controller.stream;
  }
}
