import 'package:arena_core/arena_core.dart';
import 'package:customer_app/controllers/auth_controller.dart';
import 'package:customer_app/controllers/seat_booking_controller.dart';
import 'package:customer_app/screens/customer_home_screen.dart';
import 'package:customer_app/screens/my_tickets_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _StubAuthRepository implements AuthRepository {
  @override
  Stream<User?> authStateChanges() => const Stream<User?>.empty();

  @override
  User? get currentFirebaseUser => null;

  @override
  Future<AppUser?> getCurrentAppUser() async => AppUser(
        uid: 'uid_1',
        name: 'User One',
        email: 'user1@test.com',
        createdAt: DateTime(2026, 12, 7),
      );

  @override
  Future<AppUser> login({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<void> logout() async {}

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) =>
      throw UnimplementedError();
}

void main() {
  group('Customer SeatBookingController real-time seat blocking', () {
    test('immediately removes seats booked by User 2 from User 1 pending selection',
        () async {
      final firestore = FakeFirebaseFirestore();
      final showRepo = ShowRepository(firestore: firestore);
      final bookingRepo = BookingRepository(firestore: firestore);

      final showId = await showRepo.createShow(
        title: 'Arena Esports Championship',
        description: 'Live finals match',
        imageBase64: 'dGVzdA==',
        showDate: DateTime(2026, 12, 20),
        slots: const [
          TimeSlotInput(label: '7:00 PM Main Event', time24h: '19:00'),
        ],
      );

      final user1Controller = SeatBookingController(
        showRepository: showRepo,
        bookingRepository: bookingRepo,
        showId: showId,
        initialSlotId: 'slot_0',
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      user1Controller.toggleSeat(12);
      user1Controller.toggleSeat(14);
      expect(user1Controller.sortedSelectedSeats, equals([12, 14]));

      final user2 = AppUser(
        uid: 'uid_2',
        name: 'User Two',
        email: 'user2@test.com',
        createdAt: DateTime(2026, 12, 7),
      );
      await bookingRepo.bookSeats(
        showId: showId,
        slotId: 'slot_0',
        seatNumbers: [12, 13],
        customer: user2,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(user1Controller.sortedSelectedSeats, equals([14]));
      expect(user1Controller.conflictNotice, contains('#12'));
      expect(user1Controller.slot!.isSeatBooked(12), isTrue);
      expect(user1Controller.slot!.isSeatBooked(13), isTrue);

      user1Controller.toggleSeat(13);
      expect(user1Controller.sortedSelectedSeats, equals([14]));

      user1Controller.dispose();
    });
  });

  group('CustomerHomeScreen search by title', () {
    testWidgets('filters streamed shows case-insensitively by title',
        (tester) async {
      final firestore = FakeFirebaseFirestore();
      final showRepo = ShowRepository(firestore: firestore);
      final bookingRepo = BookingRepository(firestore: firestore);
      final authRepo = _StubAuthRepository();

      await showRepo.createShow(
        title: 'Nitro Motocross Stunt Show',
        description: 'Stunts',
        imageBase64: 'dGVzdA==',
        showDate: DateTime(2026, 12, 20),
        slots: const [TimeSlotInput(label: '2:00 PM', time24h: '14:00')],
      );
      await showRepo.createShow(
        title: 'Valorant Arena Finals',
        description: 'Esports',
        imageBase64: 'dGVzdA==',
        showDate: DateTime(2026, 12, 21),
        slots: const [TimeSlotInput(label: '7:00 PM', time24h: '19:00')],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthRepository>.value(value: authRepo),
            Provider<ShowRepository>.value(value: showRepo),
            Provider<BookingRepository>.value(value: bookingRepo),
            ChangeNotifierProvider<AuthController>(
              create: (_) => AuthController(authRepository: authRepo),
            ),
          ],
          child: MaterialApp(
            theme: ArenaTheme.customerTheme(),
            home: const CustomerHomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nitro Motocross Stunt Show'), findsOneWidget);
      expect(find.text('Valorant Arena Finals'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'esports');
      await tester.pumpAndSettle();
      // Search is by title, so 'esports' matches none of the titles
      expect(find.text('No shows match "esports".'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'stunt');
      await tester.pumpAndSettle();
      expect(find.text('Nitro Motocross Stunt Show'), findsOneWidget);
      expect(find.text('Valorant Arena Finals'), findsNothing);
    });
  });

  group('MyTicketsScreen', () {
    testWidgets('displays booked seats for the signed-in customer',
        (tester) async {
      final firestore = FakeFirebaseFirestore();
      final showRepo = ShowRepository(firestore: firestore);
      final bookingRepo = BookingRepository(firestore: firestore);
      final authRepo = _StubAuthRepository();

      final showId = await showRepo.createShow(
        title: 'Arena Stunt Night',
        description: 'Live arena stunts',
        imageBase64: 'dGVzdA==',
        showDate: DateTime(2026, 12, 20),
        slots: const [
          TimeSlotInput(label: '7:00 PM Main Event', time24h: '19:00'),
        ],
      );

      final user = (await authRepo.getCurrentAppUser())!;
      await bookingRepo.bookSeats(
        showId: showId,
        slotId: 'slot_0',
        seatNumbers: [5, 6],
        customer: user,
      );

      final authController = AuthController(authRepository: authRepo);
      await authController.loadCurrentUser();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthRepository>.value(value: authRepo),
            Provider<ShowRepository>.value(value: showRepo),
            Provider<BookingRepository>.value(value: bookingRepo),
            ChangeNotifierProvider<AuthController>.value(value: authController),
          ],
          child: MaterialApp(
            theme: ArenaTheme.customerTheme(),
            home: const MyTicketsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Arena Stunt Night'), findsOneWidget);
      expect(find.text('Seat #5'), findsOneWidget);
      expect(find.text('Seat #6'), findsOneWidget);
    });
  });
}
