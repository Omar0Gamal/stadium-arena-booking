import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/cubits/vendor_notifications_cubit.dart';
import 'package:vendor_app/cubits/vendor_show_detail_cubit.dart';
import 'package:vendor_app/cubits/vendor_shows_cubit.dart';
import 'package:vendor_app/services/vendor_notification_service.dart';

class _MockShowRepository extends Mock implements ShowRepository {}

class _MockBookingRepository extends Mock implements BookingRepository {}

class _MockNotificationService extends Mock
    implements VendorNotificationService {}

ShowModel _makeShow(String id, String title, {int booked = 0}) {
  return ShowModel(
    id: id,
    title: title,
    description: 'Description for $title',
    imageBase64: '',
    showDate: DateTime(2026, 12, 20),
    seatsPerSlot: 47,
    slotCount: 1,
    slotPreviews: const [
      SlotPreview(slotId: 'slot_0', label: '7:00 PM', time24h: '19:00'),
    ],
    totalBookedSeats: booked,
    createdAt: DateTime(2026, 12, 8),
  );
}

BookingEvent _makeEvent(String id, DateTime createdAt) {
  return BookingEvent(
    id: id,
    showId: 'show_1',
    showTitle: 'Arena Finals',
    slotId: 'slot_0',
    slotLabel: '7:00 PM',
    customerId: 'uid_1',
    customerName: 'Alice',
    customerEmail: 'alice@test.com',
    seatNumbers: const [12],
    newlyBookedCount: 1,
    slotBookedCount: 1,
    showTotalBookedCount: 1,
    createdAt: createdAt,
  );
}

TimeSlotModel _makeSlot(String id, String label) {
  return TimeSlotModel(
    id: id,
    label: label,
    time24h: '19:00',
    sortOrder: 0,
    totalSeats: 47,
    bookedCount: 0,
    seats: const {},
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_makeEvent('fallback', DateTime(2026, 12, 8)));
  });

  group('VendorShowsCubit', () {
    test('applies incremental deltas, deletes show, and cancels stream on close',
        () async {
      final showRepo = _MockShowRepository();
      var cancelled = false;
      final deltas = StreamController<List<DocumentDelta<ShowModel>>>(
        onCancel: () => cancelled = true,
      );

      when(
        () => showRepo.watchShows(
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).thenAnswer((_) => deltas.stream);
      when(() => showRepo.deleteShow('s1')).thenAnswer((_) async {});

      final cubit = VendorShowsCubit(showRepository: showRepo);

      final s1 = _makeShow('s1', 'Stunt Night');
      deltas.add([
        DocumentDelta(
          id: 's1',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 0,
          data: s1,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.collection.orderedIds, equals(['s1']));

      await cubit.deleteShow(s1);
      expect(cubit.state.feedbackMessage, contains('Deleted "Stunt Night"'));
      verify(() => showRepo.deleteShow('s1')).called(1);

      await cubit.close();
      expect(cancelled, isTrue);
      await deltas.close();
    });

    blocTest<VendorShowsCubit, VendorShowsState>(
      'blocTest verifies incremental add and modify state emissions',
      build: () {
        final showRepo = _MockShowRepository();
        final s1 = _makeShow('s1', 'Arena Night');
        final s1Updated = _makeShow('s1', 'Arena Night', booked: 4);
        when(
          () => showRepo.watchShows(
            onInitialEmpty: any(named: 'onInitialEmpty'),
          ),
        ).thenAnswer(
          (_) => Stream.fromIterable([
            [
              DocumentDelta(
                id: 's1',
                type: CollectionChangeType.added,
                oldIndex: -1,
                newIndex: 0,
                data: s1,
              ),
            ],
            [
              DocumentDelta(
                id: 's1',
                type: CollectionChangeType.modified,
                oldIndex: 0,
                newIndex: 0,
                data: s1Updated,
              ),
            ],
          ]),
        );
        return VendorShowsCubit(showRepository: showRepo);
      },
      expect: () => [
        VendorShowsState(
          collection: OrderedCollection<ShowModel>(
            byId: {'s1': _makeShow('s1', 'Arena Night')},
            orderedIds: const ['s1'],
          ),
          isLoading: false,
        ),
        VendorShowsState(
          collection: OrderedCollection<ShowModel>(
            byId: {'s1': _makeShow('s1', 'Arena Night', booked: 4)},
            orderedIds: const ['s1'],
          ),
          isLoading: false,
        ),
      ],
    );
  });

  group('VendorNotificationsCubit', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test(
        'uses single delta listener, suppresses OS alert on initial load, alerts only on new post-initial additions, and cancels on close',
        () async {
      final bookingRepo = _MockBookingRepository();
      final notifService = _MockNotificationService();
      var eventsCancelled = false;
      var tapsCancelled = false;

      final deltas = StreamController<List<DocumentDelta<BookingEvent>>>(
        onCancel: () => eventsCancelled = true,
      );
      final taps = StreamController<({String showId, String slotId})>(
        onCancel: () => tapsCancelled = true,
      );

      when(
        () => bookingRepo.watchBookingEvents(
          limit: any(named: 'limit'),
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).thenAnswer((_) => deltas.stream);
      when(() => notifService.onNotificationTap)
          .thenAnswer((_) => taps.stream);
      when(() => notifService.showBookingNotification(any()))
          .thenAnswer((_) async {});

      final cubit = VendorNotificationsCubit(
        bookingRepository: bookingRepo,
        notificationService: notifService,
      );

      await cubit.start();
      // Second start() call must be a no-op (re-entry guard).
      await cubit.start();

      final historicalEvent =
          _makeEvent('ev_old', DateTime.now().subtract(const Duration(hours: 2)));
      deltas.add([
        DocumentDelta(
          id: 'ev_old',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 0,
          data: historicalEvent,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.collection.orderedIds, equals(['ev_old']));
      expect(cubit.state.latestBannerEvent, isNull);
      verifyNever(() => notifService.showBookingNotification(any()));

      // Post-initial new booking -> fires OS notification & banner.
      final newEvent =
          _makeEvent('ev_new', DateTime.now().add(const Duration(seconds: 5)));
      deltas.add([
        DocumentDelta(
          id: 'ev_new',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 0,
          data: newEvent,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.collection.orderedIds, equals(['ev_new', 'ev_old']));
      expect(cubit.state.latestBannerEvent, equals(newEvent));
      expect(cubit.state.bannerHapticSeq, equals(1));
      verify(() => notifService.showBookingNotification(newEvent)).called(1);

      // Re-emitting already-seen ID must not trigger a duplicate alert.
      deltas.add([
        DocumentDelta(
          id: 'ev_new',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 0,
          data: newEvent,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      verify(() => notifService.onNotificationTap).called(1);
      verifyNoMoreInteractions(notifService);

      verify(
        () => bookingRepo.watchBookingEvents(
          limit: 50,
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).called(1);

      await cubit.close();
      expect(eventsCancelled, isTrue);
      expect(tapsCancelled, isTrue);
      await deltas.close();
      await taps.close();
    });

    blocTest<VendorNotificationsCubit, VendorNotificationsState>(
      'blocTest triggers notification and banner after empty initial snapshot',
      build: () {
        final bookingRepo = _MockBookingRepository();
        final notifService = _MockNotificationService();
        final newEvent = _makeEvent('ev_first', DateTime(2026, 12, 9));
        when(
          () => bookingRepo.watchBookingEvents(
            limit: any(named: 'limit'),
            onInitialEmpty: any(named: 'onInitialEmpty'),
          ),
        ).thenAnswer((invocation) {
          final onInitialEmpty =
              invocation.namedArguments[#onInitialEmpty] as void Function()?;
          return Stream<List<DocumentDelta<BookingEvent>>>.multi((controller) {
            onInitialEmpty?.call();
            Future<void>.microtask(() {
              controller.add([
                DocumentDelta(
                  id: 'ev_first',
                  type: CollectionChangeType.added,
                  oldIndex: -1,
                  newIndex: 0,
                  data: newEvent,
                ),
              ]);
            });
          });
        });
        when(() => notifService.onNotificationTap)
            .thenAnswer((_) => const Stream.empty());
        when(() => notifService.showBookingNotification(any()))
            .thenAnswer((_) async {});
        return VendorNotificationsCubit(
          bookingRepository: bookingRepo,
          notificationService: notifService,
        );
      },
      act: (cubit) async {
        await cubit.start();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      },
      verify: (cubit) {
        expect(cubit.state.isLoading, isFalse);
        expect(cubit.state.collection.orderedIds, equals(['ev_first']));
        expect(cubit.state.latestBannerEvent?.id, equals('ev_first'));
        expect(cubit.state.bannerHapticSeq, equals(1));
      },
    );
  });

  group('VendorShowDetailCubit', () {
    test('switching selectedSlotId never restarts Firestore streams', () async {
      final showRepo = _MockShowRepository();
      var showCancelled = false;
      var slotsCancelled = false;

      final showCtrl = StreamController<ShowModel?>(
        onCancel: () => showCancelled = true,
      );
      final slotsCtrl = StreamController<List<DocumentDelta<TimeSlotModel>>>(
        onCancel: () => slotsCancelled = true,
      );

      when(() => showRepo.watchShow('show_1'))
          .thenAnswer((_) => showCtrl.stream);
      when(
        () => showRepo.watchSlots(
          'show_1',
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).thenAnswer((_) => slotsCtrl.stream);

      final cubit = VendorShowDetailCubit(
        showRepository: showRepo,
        showId: 'show_1',
      );

      showCtrl.add(_makeShow('show_1', 'Finals'));
      slotsCtrl.add([
        DocumentDelta(
          id: 'slot_0',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 0,
          data: _makeSlot('slot_0', '2:00 PM'),
        ),
        DocumentDelta(
          id: 'slot_1',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 1,
          data: _makeSlot('slot_1', '7:00 PM'),
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.effectiveSlotId, equals('slot_0'));
      cubit.selectSlot('slot_1');
      expect(cubit.state.effectiveSlotId, equals('slot_1'));

      verify(() => showRepo.watchShow('show_1')).called(1);
      verify(
        () => showRepo.watchSlots(
          'show_1',
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).called(1);

      await cubit.close();
      expect(showCancelled, isTrue);
      expect(slotsCancelled, isTrue);
      await showCtrl.close();
      await slotsCtrl.close();
    });
  });
}
