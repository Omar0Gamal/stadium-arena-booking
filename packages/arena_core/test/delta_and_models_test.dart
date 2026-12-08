import 'package:arena_core/arena_core.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Domain models Equatable & deterministic timestamps', () {
    test('models implement value equality across nested Lists and Maps', () {
      final dt = DateTime(2026, 12, 8, 18, 0);

      final bookingA = SeatBooking(
        userId: 'u1',
        userName: 'Alice',
        userEmail: 'alice@test.com',
        bookedAt: dt,
      );
      final bookingB = SeatBooking(
        userId: 'u1',
        userName: 'Alice',
        userEmail: 'alice@test.com',
        bookedAt: dt,
      );
      expect(bookingA, equals(bookingB));

      final slotA = TimeSlotModel(
        id: 'slot_0',
        label: '7:00 PM',
        time24h: '19:00',
        sortOrder: 0,
        totalSeats: 47,
        bookedCount: 1,
        seats: {12: bookingA},
      );
      final slotB = TimeSlotModel(
        id: 'slot_0',
        label: '7:00 PM',
        time24h: '19:00',
        sortOrder: 0,
        totalSeats: 47,
        bookedCount: 1,
        seats: {12: bookingB},
      );
      expect(slotA, equals(slotB));

      final showA = ShowModel(
        id: 's1',
        title: 'Finals',
        description: 'Live',
        imageBase64: '',
        showDate: dt,
        seatsPerSlot: 47,
        slotCount: 1,
        slotPreviews: const [
          SlotPreview(slotId: 'slot_0', label: '7:00 PM', time24h: '19:00'),
        ],
        totalBookedSeats: 1,
        createdAt: dt,
      );
      final showB = ShowModel(
        id: 's1',
        title: 'Finals',
        description: 'Live',
        imageBase64: '',
        showDate: dt,
        seatsPerSlot: 47,
        slotCount: 1,
        slotPreviews: const [
          SlotPreview(slotId: 'slot_0', label: '7:00 PM', time24h: '19:00'),
        ],
        totalBookedSeats: 1,
        createdAt: dt,
      );
      expect(showA, equals(showB));

      final eventA = BookingEvent(
        id: 'e1',
        showId: 's1',
        showTitle: 'Finals',
        slotId: 'slot_0',
        slotLabel: '7:00 PM',
        customerId: 'u1',
        customerName: 'Alice',
        customerEmail: 'alice@test.com',
        seatNumbers: const [12, 13],
        newlyBookedCount: 2,
        slotBookedCount: 2,
        showTotalBookedCount: 2,
        createdAt: dt,
      );
      final eventB = BookingEvent(
        id: 'e1',
        showId: 's1',
        showTitle: 'Finals',
        slotId: 'slot_0',
        slotLabel: '7:00 PM',
        customerId: 'u1',
        customerName: 'Alice',
        customerEmail: 'alice@test.com',
        seatNumbers: const [12, 13],
        newlyBookedCount: 2,
        slotBookedCount: 2,
        showTotalBookedCount: 2,
        createdAt: dt,
      );
      expect(eventA, equals(eventB));
    });

    test('null Firestore timestamps map deterministically to epoch 0',
        () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('shows').doc('legacy_1').set({
        'title': 'No Timestamp Show',
        'description': 'Legacy',
        'imageBase64': 'bGVnYWN5',
        'seatsPerSlot': 47,
        'slotCount': 1,
        'slotPreviews': const [],
        'totalBookedSeats': 0,
      });

      final repo = ShowRepository(firestore: firestore);
      final first = await repo.watchShow('legacy_1').first;
      final second = await repo.watchShow('legacy_1').first;

      expect(first, isNotNull);
      expect(first!.createdAt, equals(DateTime.fromMillisecondsSinceEpoch(0)));
      expect(first.showDate, equals(DateTime.fromMillisecondsSinceEpoch(0)));
      expect(first, equals(second));
      // Legacy inline fallback works without needing show_images doc.
      expect(
        await repo.fetchShowImage('legacy_1', inlineFallback: first.imageBase64),
        equals('bGVnYWN5'),
      );
    });
  });

  group('applyDocumentDeltas & BoundedIdCache', () {
    test('handles added, modified, reordered, and removed deltas accurately',
        () {
      var col = const OrderedCollection<String>();

      // Initial additions
      col = applyDocumentDeltas(col, const [
        DocumentDelta(
          id: 'a',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 0,
          data: 'Alpha',
        ),
        DocumentDelta(
          id: 'b',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 1,
          data: 'Beta',
        ),
        DocumentDelta(
          id: 'c',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 2,
          data: 'Gamma',
        ),
      ]);
      expect(col.orderedIds, equals(['a', 'b', 'c']));
      expect(col.items, equals(['Alpha', 'Beta', 'Gamma']));

      // Modify in place
      col = applyDocumentDeltas(col, const [
        DocumentDelta(
          id: 'b',
          type: CollectionChangeType.modified,
          oldIndex: 1,
          newIndex: 1,
          data: 'Beta-2',
        ),
      ]);
      expect(col.orderedIds, equals(['a', 'b', 'c']));
      expect(col['b'], equals('Beta-2'));

      // Modify with index move (c moves from index 2 to 0)
      col = applyDocumentDeltas(col, const [
        DocumentDelta(
          id: 'c',
          type: CollectionChangeType.modified,
          oldIndex: 2,
          newIndex: 0,
          data: 'Gamma-top',
        ),
      ]);
      expect(col.orderedIds, equals(['c', 'a', 'b']));
      expect(col.items, equals(['Gamma-top', 'Alpha', 'Beta-2']));

      // Remove middle item
      col = applyDocumentDeltas(col, const [
        DocumentDelta(
          id: 'a',
          type: CollectionChangeType.removed,
          oldIndex: 1,
          newIndex: -1,
        ),
      ]);
      expect(col.orderedIds, equals(['c', 'b']));
      expect(col.containsId('a'), isFalse);

      // Empty delta returns exact same instance
      final unchanged = applyDocumentDeltas(col, const []);
      expect(identical(unchanged, col), isTrue);
    });

    test('BoundedIdCache evicts oldest IDs FIFO when exceeding maxEntries', () {
      final cache = BoundedIdCache(maxEntries: 3);
      expect(cache.add('id1'), isTrue);
      expect(cache.add('id2'), isTrue);
      expect(cache.add('id3'), isTrue);
      expect(cache.add('id2'), isFalse); // already present
      expect(cache.length, equals(3));

      expect(cache.add('id4'), isTrue);
      expect(cache.length, equals(3));
      expect(cache.contains('id1'), isFalse);
      expect(cache.contains('id2'), isTrue);
      expect(cache.contains('id4'), isTrue);
    });
  });

  group('Firestore delta-only stream behavior', () {
    test('modifying 1 show emits only a single modified DocumentDelta',
        () async {
      final firestore = FakeFirebaseFirestore();
      final showRepo = ShowRepository(firestore: firestore);
      final bookingRepo = BookingRepository(firestore: firestore);

      final show1 = await showRepo.createShow(
        title: 'Show One',
        description: 'Desc 1',
        imageBase64: 'aW1nMQ==',
        showDate: DateTime(2026, 12, 20),
        slots: const [TimeSlotInput(label: '7:00 PM', time24h: '19:00')],
      );
      final show2 = await showRepo.createShow(
        title: 'Show Two',
        description: 'Desc 2',
        imageBase64: 'aW1nMg==',
        showDate: DateTime(2026, 12, 21),
        slots: const [TimeSlotInput(label: '7:00 PM', time24h: '19:00')],
      );

      final emissions = <List<DocumentDelta<ShowModel>>>[];
      final sub = showRepo.watchShows().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Initial snapshot emits both added shows.
      expect(emissions.length, equals(1));
      expect(emissions[0].length, equals(2));
      expect(
        emissions[0].every((d) => d.type == CollectionChangeType.added),
        isTrue,
      );

      // Book a seat on show1 (updates show1.totalBookedSeats only).
      await bookingRepo.bookSeats(
        showId: show1,
        slotId: 'slot_0',
        seatNumbers: [7],
        customer: AppUser(
          uid: 'u1',
          name: 'Alice',
          email: 'alice@test.com',
          createdAt: DateTime(2026, 12, 8),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(emissions.length, equals(2));
      expect(emissions[1].length, equals(1));
      expect(emissions[1].single.id, equals(show1));
      expect(emissions[1].single.type, equals(CollectionChangeType.modified));
      expect(emissions[1].single.data!.totalBookedSeats, equals(1));

      // Delete show2 -> emits a single removed delta for show2 only.
      await showRepo.deleteShow(show2);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(emissions.length, equals(3));
      expect(emissions[2].length, equals(1));
      expect(emissions[2].single.id, equals(show2));
      expect(emissions[2].single.type, equals(CollectionChangeType.removed));
      expect(emissions[2].single.data, isNull);

      await sub.cancel();
    });

    test('empty initial collection triggers onInitialEmpty without emitting []',
        () async {
      final firestore = FakeFirebaseFirestore();
      final showRepo = ShowRepository(firestore: firestore);

      var initialEmptyCalled = false;
      final emissions = <List<DocumentDelta<ShowModel>>>[];
      final sub = showRepo
          .watchShows(onInitialEmpty: () => initialEmptyCalled = true)
          .listen(emissions.add);

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(initialEmptyCalled, isTrue);
      expect(emissions, isEmpty);

      await sub.cancel();
    });
  });
}
