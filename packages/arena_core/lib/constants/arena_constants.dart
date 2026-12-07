class ArenaConstants {
  ArenaConstants._();

  static const int totalSeats = 47;
  static const int minTimeSlots = 1;
  static const int maxTimeSlots = 5;
  static const int maxImageBytes = 350 * 1024;
}

class ArenaSeatLayout {
  ArenaSeatLayout._();

  static const int totalSeats = ArenaConstants.totalSeats;
  static const int rows = 5;
  static const int columns = 11;
  static const int aisleStartCol = 4;
  static const int aisleEndCol = 5;

  // Rows 0..3 have a 2-column center aisle (cols 4 & 5); row 4 spans all 11 cols.
  // (4 + 5) * 4 + 11 = 47 seats.
  static bool isAisle(int row, int col) {
    return row < 4 && col >= aisleStartCol && col <= aisleEndCol;
  }

  static List<List<int?>> buildGrid() {
    var seatNumber = 1;
    return List<List<int?>>.generate(rows, (row) {
      return List<int?>.generate(columns, (col) {
        if (isAisle(row, col)) return null;
        return seatNumber++;
      }, growable: false);
    }, growable: false);
  }

  static List<int> get allSeatNumbers =>
      List<int>.generate(totalSeats, (index) => index + 1, growable: false);

  static bool isValidSeat(int seatNumber) =>
      seatNumber >= 1 && seatNumber <= totalSeats;
}
