import 'package:arena_core/arena_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ArenaSeatLayout (47-seat specification)', () {
    test('produces exact 5x11 grid containing sequential seats 1..47', () {
      final grid = ArenaSeatLayout.buildGrid();

      expect(grid.length, equals(5));
      for (final row in grid) {
        expect(row.length, equals(11));
      }

      final seats = <int>[];
      for (final row in grid) {
        for (final cell in row) {
          if (cell != null) seats.add(cell);
        }
      }

      expect(seats.length, equals(47));
      expect(seats, equals(List<int>.generate(47, (i) => i + 1)));
    });

    test('places 2-column center aisle in rows 0..3 and fills row 4 completely',
        () {
      final grid = ArenaSeatLayout.buildGrid();

      for (var row = 0; row < 4; row++) {
        // Left wing: 4 seats (cols 0..3)
        for (var col = 0; col < 4; col++) {
          expect(grid[row][col], isNotNull);
        }
        // Center aisle: 2 empty cols (4, 5)
        expect(grid[row][4], isNull);
        expect(grid[row][5], isNull);
        // Right wing: 5 seats (cols 6..10)
        for (var col = 6; col < 11; col++) {
          expect(grid[row][col], isNotNull);
        }
      }

      // Row 4: all 11 columns filled (seats 37..47)
      expect(grid[4], equals([37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47]));
    });

    test('places scenario seats #12 and #13 adjacent in row 1', () {
      final grid = ArenaSeatLayout.buildGrid();
      expect(grid[1][2], equals(12));
      expect(grid[1][3], equals(13));
    });
  });
}
