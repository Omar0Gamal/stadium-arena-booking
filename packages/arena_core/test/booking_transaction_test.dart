import 'package:arena_core/arena_core.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late ShowRepository showRepo;
  late BookingRepository bookingRepo;

  final user1 = AppUser(
    uid: 'uid_1',
    name: 'User One',
    email: 'user1@test.com',
    createdAt: DateTime(2026, 12, 7),
  );
  final user2 = AppUser(
    uid: 'uid_2',
    name: 'User Two',
    email: 'user2@test.com',
    createdAt: DateTime(2026, 12, 7),
  );

  setUp(() {
    firestore = FakeFirebaseFirestore();
    showRepo = ShowRepository(firestore: firestore);
    bookingRepo = BookingRepository(firestore: firestore);
  });

  group('ShowRepository & BookingRepository', () {
    test('enforces max 5 time slots and creates 47-seat sessions', () async {
      await expectLater(
        showRepo.createShow(
          title: 'Too Many Slots',
          description: 'Invalid slot count',
          imageBase64: 'dGVzdA==',
          showDate: DateTime(2026, 12, 20),
          slots: List.generate(
            6,
            (i) => TimeSlotInput(label: 'Slot $i', time24h: '1$i:00'),
          ),
        ),
        throwsA(isA<ArenaValidationException>()),
      );

      final showId = await showRepo.createShow(
        title: 'Esports Finals',
        description: 'Live 5v5 tournament',
        imageBase64: 'dGVzdA==',
        showDate: DateTime(2026, 12, 20),
        slots: const [
          TimeSlotInput(label: '2:00 PM Afternoon Session', time24h: '14:00'),
          TimeSlotInput(label: '7:00 PM Main Event', time24h: '19:00'),
        ],
      );

      final show = await showRepo.watchShow(showId).first;
      final slotDeltas = await showRepo.watchSlots(showId).first;
      final slots = applyDocumentDeltas(
        const OrderedCollection<TimeSlotModel>(),
        slotDeltas,
      ).items;

      expect(show, isNotNull);
      expect(show!.seatsPerSlot, equals(47));
      expect(show.slotCount, equals(2));
      // Image is decoupled into show_images/{showId}, not inline on shows/{showId}.
      expect(show.imageBase64, isEmpty);
      expect(await showRepo.fetchShowImage(showId), equals('dGVzdA=='));

      expect(slots.length, equals(2));
      expect(slots[0].totalSeats, equals(47));
      expect(slots[0].bookedCount, equals(0));
    });

    test('books seats atomically, creates booking_event, and rejects conflicts',
        () async {
      final showId = await showRepo.createShow(
        title: 'Stunt Arena Live',
        description: 'High-flying motocross stunt show',
        imageBase64: 'dGVzdA==',
        showDate: DateTime(2026, 12, 22),
        slots: const [
          TimeSlotInput(label: '7:00 PM Main Event', time24h: '19:00'),
        ],
      );

      // User 1 books seats #1 and #2
      final event1 = await bookingRepo.bookSeats(
        showId: showId,
        slotId: 'slot_0',
        seatNumbers: [1, 2],
        customer: user1,
      );
      expect(event1.slotBookedCount, equals(2));
      expect(event1.showTotalBookedCount, equals(2));
      expect(event1.seatNumbers, equals([1, 2]));

      // User 2 books seats #12 and #13
      final event2 = await bookingRepo.bookSeats(
        showId: showId,
        slotId: 'slot_0',
        seatNumbers: [13, 12],
        customer: user2,
      );
      expect(event2.slotBookedCount, equals(4));
      expect(event2.showTotalBookedCount, equals(4));
      expect(event2.seatNumbers, equals([12, 13]));

      // User 1 attempts to book #12 and #14 -> must reject with conflict [#12]
      await expectLater(
        bookingRepo.bookSeats(
          showId: showId,
          slotId: 'slot_0',
          seatNumbers: [12, 14],
          customer: user1,
        ),
        throwsA(
          isA<SeatAlreadyBookedException>()
              .having((e) => e.conflictingSeats, 'conflictingSeats', [12]),
        ),
      );

      // Verify seat #14 was NOT partially booked after conflict abort
      final slot = await showRepo.watchSlot(showId, 'slot_0').first;
      expect(slot!.bookedCount, equals(4));
      expect(slot.isSeatBooked(14), isFalse);
      expect(slot.isSeatBookedBy(12, user2.uid), isTrue);

      final eventDeltas = await bookingRepo.watchBookingEvents().first;
      final events = applyDocumentDeltas(
        const OrderedCollection<BookingEvent>(),
        eventDeltas,
      ).items;
      expect(events.length, equals(2));

      final user1Deltas = await bookingRepo.watchUserBookings(user1.uid).first;
      final user1Bookings = applyDocumentDeltas(
        const OrderedCollection<BookingEvent>(),
        user1Deltas,
      ).items;
      expect(user1Bookings.length, equals(1));
      expect(user1Bookings.first.seatNumbers, equals([1, 2]));
    });

    test('deleteShow cascade-deletes parent show, nested slots, and show_images',
        () async {
      final showId = await showRepo.createShow(
        title: 'Temporary Show',
        description: 'To be deleted',
        imageBase64: 'dGVzdA==',
        showDate: DateTime(2026, 12, 25),
        slots: const [
          TimeSlotInput(label: '2:00 PM', time24h: '14:00'),
          TimeSlotInput(label: '7:00 PM', time24h: '19:00'),
        ],
      );

      final imageDocBefore =
          await firestore.collection('show_images').doc(showId).get();
      expect(imageDocBefore.exists, isTrue);

      await showRepo.deleteShow(showId);

      final showSnap = await firestore.collection('shows').doc(showId).get();
      final slotsSnap = await firestore
          .collection('shows')
          .doc(showId)
          .collection('slots')
          .get();
      final imageDocAfter =
          await firestore.collection('show_images').doc(showId).get();

      expect(showSnap.exists, isFalse);
      expect(slotsSnap.docs, isEmpty);
      expect(imageDocAfter.exists, isFalse);
    });
  });
}
