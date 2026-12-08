import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:customer_app/cubits/auth_cubit.dart';
import 'package:customer_app/cubits/seat_booking_cubit.dart';
import 'package:customer_app/cubits/shows_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockShowRepository extends Mock implements ShowRepository {}

class _MockBookingRepository extends Mock implements BookingRepository {}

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

TimeSlotModel _makeSlot(
  String id,
  String label, {
  Map<int, SeatBooking> seats = const {},
}) {
  return TimeSlotModel(
    id: id,
    label: label,
    time24h: '19:00',
    sortOrder: 0,
    totalSeats: 47,
    bookedCount: seats.length,
    seats: seats,
  );
}

void main() {
  final testUser = AppUser(
    uid: 'uid_1',
    name: 'User One',
    email: 'user1@test.com',
    createdAt: DateTime(2026, 12, 8),
  );

  group('AuthCubit', () {
    late _MockAuthRepository authRepo;
    late StreamController<AppUser?> authStream;

    setUp(() {
      authRepo = _MockAuthRepository();
      authStream = StreamController<AppUser?>();
      when(() => authRepo.authStateChanges())
          .thenAnswer((_) => authStream.stream);
    });

    tearDown(() async {
      await authStream.close();
    });

    blocTest<AuthCubit, AuthState>(
      'emits authenticated and unauthenticated states and cancels stream on close',
      build: () => AuthCubit(authRepository: authRepo),
      act: (cubit) async {
        authStream.add(testUser);
        await Future<void>.delayed(Duration.zero);
        authStream.add(null);
        await Future<void>.delayed(Duration.zero);
      },
      expect: () => [
        AuthState(status: AuthStatus.authenticated, user: testUser),
        const AuthState(status: AuthStatus.unauthenticated),
      ],
      verify: (_) {
        // blocTest closes the cubit before running verify; listener must be canceled.
        expect(authStream.hasListener, isFalse);
      },
    );

    test('cancels authStateChanges subscription on close()', () async {
      var cancelled = false;
      final localAuthRepo = _MockAuthRepository();
      final controller = StreamController<AppUser?>(
        onCancel: () => cancelled = true,
      );
      when(() => localAuthRepo.authStateChanges())
          .thenAnswer((_) => controller.stream);

      // Attach and cancel authStream so tearDown's close() completes cleanly.
      final dummySub = authStream.stream.listen((_) {});
      await dummySub.cancel();

      final cubit = AuthCubit(authRepository: localAuthRepo);
      await cubit.close();

      expect(cancelled, isTrue);
      await controller.close();
    });

    blocTest<AuthCubit, AuthState>(
      'surfaces mapped AuthFailureException message on login failure',
      setUp: () {
        when(
          () => authRepo.login(
            email: 'bad@test.com',
            password: 'wrongpassword',
          ),
        ).thenThrow(
          const AuthFailureException(
            code: 'invalid-credential',
            message: 'Incorrect email or password.',
          ),
        );
      },
      build: () => AuthCubit(authRepository: authRepo),
      act: (cubit) => cubit.login(
        email: 'bad@test.com',
        password: 'wrongpassword',
      ),
      expect: () => [
        const AuthState(isSubmitting: true),
        const AuthState(
          isSubmitting: false,
          errorMessage: 'Incorrect email or password.',
        ),
      ],
    );
  });

  group('ShowsCubit', () {
    late _MockShowRepository showRepo;
    late StreamController<List<DocumentDelta<ShowModel>>> deltaController;
    late bool cancelled;

    setUp(() {
      showRepo = _MockShowRepository();
      cancelled = false;
      deltaController = StreamController<List<DocumentDelta<ShowModel>>>(
        onCancel: () => cancelled = true,
      );
      when(
        () => showRepo.watchShows(
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).thenAnswer((_) => deltaController.stream);
    });

    tearDown(() async {
      await deltaController.close();
    });

    test('applies incremental deltas, filters search without re-subscribing, and cancels on close',
        () async {
      final cubit = ShowsCubit(showRepository: showRepo);

      final s1 = _makeShow('s1', 'Nitro Stunt Show');
      final s2 = _makeShow('s2', 'Valorant Arena Finals');
      deltaController.add([
        DocumentDelta(
          id: 's1',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 0,
          data: s1,
        ),
        DocumentDelta(
          id: 's2',
          type: CollectionChangeType.added,
          oldIndex: -1,
          newIndex: 1,
          data: s2,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.filteredIds, equals(['s1', 's2']));

      // Search filtering updates in-memory without recreating Firestore stream.
      cubit.updateSearchQuery('stunt');
      expect(cubit.state.filteredIds, equals(['s1']));

      // Modify only s1
      final s1Updated = _makeShow('s1', 'Nitro Stunt Show', booked: 5);
      deltaController.add([
        DocumentDelta(
          id: 's1',
          type: CollectionChangeType.modified,
          oldIndex: 0,
          newIndex: 0,
          data: s1Updated,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.collection['s1']!.totalBookedSeats, equals(5));
      expect(cubit.state.collection['s2'], equals(s2));

      // Remove s1
      deltaController.add([
        const DocumentDelta<ShowModel>(
          id: 's1',
          type: CollectionChangeType.removed,
          oldIndex: 0,
          newIndex: -1,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.collection.orderedIds, equals(['s2']));

      verify(
        () => showRepo.watchShows(
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).called(1);

      await cubit.close();
      expect(cancelled, isTrue);
    });

    blocTest<ShowsCubit, ShowsState>(
      'blocTest updates searchQuery in state without re-subscribing',
      build: () => ShowsCubit(showRepository: showRepo),
      act: (cubit) {
        deltaController.add([
          DocumentDelta(
            id: 's1',
            type: CollectionChangeType.added,
            oldIndex: -1,
            newIndex: 0,
            data: _makeShow('s1', 'Nitro Stunt Show'),
          ),
        ]);
        cubit.updateSearchQuery('nitro');
      },
      verify: (cubit) {
        expect(cubit.state.searchQuery, equals('nitro'));
        expect(cubit.state.filteredIds, equals(['s1']));
        verify(
          () => showRepo.watchShows(
            onInitialEmpty: any(named: 'onInitialEmpty'),
          ),
        ).called(1);
      },
    );
  });

  group('SeatBookingCubit', () {
    late _MockShowRepository showRepo;
    late _MockBookingRepository bookingRepo;
    late StreamController<List<DocumentDelta<TimeSlotModel>>> slotDeltas;
    late bool cancelled;

    setUp(() {
      showRepo = _MockShowRepository();
      bookingRepo = _MockBookingRepository();
      cancelled = false;
      slotDeltas = StreamController<List<DocumentDelta<TimeSlotModel>>>(
        onCancel: () => cancelled = true,
      );
      when(
        () => showRepo.watchSlots(
          'show_1',
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).thenAnswer((_) => slotDeltas.stream);
    });

    tearDown(() async {
      await slotDeltas.close();
    });

    test('subscribes once to watchSlots, handles slot switch/toggle/conflict without re-subscribing, and cancels on close',
        () async {
      final cubit = SeatBookingCubit(
        showRepository: showRepo,
        bookingRepository: bookingRepo,
        showId: 'show_1',
        initialSlotId: 'slot_0',
      );

      slotDeltas.add([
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

      cubit.toggleSeat(12);
      cubit.toggleSeat(14);
      expect(cubit.state.sortedSelectedSeats, equals([12, 14]));

      // Remote booking claims seat #12 -> conflict notice + haptic signal.
      slotDeltas.add([
        DocumentDelta(
          id: 'slot_0',
          type: CollectionChangeType.modified,
          oldIndex: 0,
          newIndex: 0,
          data: _makeSlot(
            'slot_0',
            '2:00 PM',
            seats: {
              12: SeatBooking(
                userId: 'uid_other',
                userName: 'Other',
                userEmail: 'other@test.com',
                bookedAt: DateTime(2026, 12, 8),
              ),
            },
          ),
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.sortedSelectedSeats, equals([14]));
      expect(cubit.state.conflictNotice, contains('#12'));
      expect(cubit.state.conflictHapticSeq, equals(1));

      // Switching slots clears selection in memory without creating a new stream.
      cubit.switchSlot('slot_1');
      expect(cubit.state.activeSlotId, equals('slot_1'));
      expect(cubit.state.selectedSeats, isEmpty);

      verify(
        () => showRepo.watchSlots(
          'show_1',
          onInitialEmpty: any(named: 'onInitialEmpty'),
        ),
      ).called(1);
      verifyNever(() => showRepo.watchSlot(any(), any()));

      await cubit.close();
      expect(cancelled, isTrue);
    });

    blocTest<SeatBookingCubit, SeatBookingState>(
      'blocTest toggles seats and switches slots without extra watchSlots subscriptions',
      build: () => SeatBookingCubit(
        showRepository: showRepo,
        bookingRepository: bookingRepo,
        showId: 'show_1',
        initialSlotId: 'slot_0',
      ),
      act: (cubit) async {
        slotDeltas.add([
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
        cubit
          ..toggleSeat(5)
          ..toggleSeat(6)
          ..switchSlot('slot_1');
      },
      verify: (cubit) {
        expect(cubit.state.activeSlotId, equals('slot_1'));
        expect(cubit.state.selectedSeats, isEmpty);
        verify(
          () => showRepo.watchSlots(
            'show_1',
            onInitialEmpty: any(named: 'onInitialEmpty'),
          ),
        ).called(1);
      },
    );
  });
}
