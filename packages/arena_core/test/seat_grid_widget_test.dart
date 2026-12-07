import 'package:arena_core/arena_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ArenaSeatGrid widget', () {
    testWidgets('renders all 47 seats with Figure 2 color semantics and blocks booked seats',
        (tester) async {
      final tappedSeats = <int>[];
      final bookedSeats = <int, SeatBooking>{
        12: SeatBooking(
          userId: 'user_2',
          userName: 'User Two',
          userEmail: 'user2@test.com',
          bookedAt: DateTime(2026, 12, 7),
        ),
        5: SeatBooking(
          userId: 'user_1',
          userName: 'User One',
          userEmail: 'user1@test.com',
          bookedAt: DateTime(2026, 12, 7),
        ),
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: ArenaSeatGrid(
                bookedSeats: bookedSeats,
                selectedSeats: const {13},
                currentUserId: 'user_1',
                onSeatTap: tappedSeats.add,
              ),
            ),
          ),
        ),
      );

      // All 47 seat widgets should exist without layout overflow.
      for (var seat = 1; seat <= 47; seat++) {
        expect(find.byKey(ValueKey<String>('arena_seat_$seat')), findsOneWidget);
      }

      // Verify seat colors:
      // #1 available -> white
      // #12 booked by other user -> grey
      // #13 selected by current user -> vivid green
      // #5 already booked by current user -> deep green
      Color? colorOfSeat(int seat) {
        final container = tester.widget<AnimatedContainer>(
          find.descendant(
            of: find.byKey(ValueKey<String>('arena_seat_$seat')),
            matching: find.byType(AnimatedContainer),
          ),
        );
        return (container.decoration as BoxDecoration?)?.color;
      }

      expect(colorOfSeat(1), equals(ArenaTheme.seatAvailableFill));
      expect(colorOfSeat(12), equals(ArenaTheme.seatBookedOtherFill));
      expect(colorOfSeat(13), equals(ArenaTheme.seatSelectedFill));
      expect(colorOfSeat(5), equals(ArenaTheme.seatOwnedByUserFill));

      // Tapping an available seat (#1) and selected seat (#13) triggers callback.
      await tester.tap(find.byKey(const ValueKey<String>('arena_seat_1')));
      await tester.tap(find.byKey(const ValueKey<String>('arena_seat_13')));

      // Tapping a booked seat (#12 booked by other, #5 already owned) must be blocked.
      await tester.tap(find.byKey(const ValueKey<String>('arena_seat_12')));
      await tester.tap(find.byKey(const ValueKey<String>('arena_seat_5')));

      expect(tappedSeats, equals([1, 13]));
    });

    testWidgets('vendor mode allows inspecting booked seats only', (tester) async {
      final inspectedSeats = <int>[];
      final bookedSeats = <int, SeatBooking>{
        12: SeatBooking(
          userId: 'user_2',
          userName: 'User Two',
          userEmail: 'user2@test.com',
          bookedAt: DateTime(2026, 12, 7),
        ),
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: ArenaSeatGrid(
                bookedSeats: bookedSeats,
                isVendorMode: true,
                onSeatTap: inspectedSeats.add,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey<String>('arena_seat_1')));
      await tester.tap(find.byKey(const ValueKey<String>('arena_seat_12')));

      expect(inspectedSeats, equals([12]));
    });
  });
}
