import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/arena_constants.dart';
import '../models/seat_booking.dart';
import '../theme/arena_theme.dart';

enum SeatVisualState {
  available,
  bookedOther,
  selected,
  ownedByCurrentUser,
}

typedef ArenaSeatTileBuilder = Widget Function(
  BuildContext context,
  int seatNumber,
  double tileSize,
);

class ArenaSeatGrid extends StatelessWidget {
  const ArenaSeatGrid({
    super.key,
    this.bookedSeats = const <int, SeatBooking>{},
    this.selectedSeats = const <int>{},
    this.currentUserId,
    this.isVendorMode = false,
    this.onSeatTap,
    this.seatBuilder,
  });

  final Map<int, SeatBooking> bookedSeats;
  final Set<int> selectedSeats;
  final String? currentUserId;
  final bool isVendorMode;
  final ValueChanged<int>? onSeatTap;
  final ArenaSeatTileBuilder? seatBuilder;

  static final List<List<int?>> _grid = ArenaSeatLayout.buildGrid();
  static const List<String> _rowLabels = ['A', 'B', 'C', 'D', 'E'];

  static SeatVisualState resolveSeatState({
    required int seatNumber,
    required Map<int, SeatBooking> bookedSeats,
    Set<int> selectedSeats = const <int>{},
    String? currentUserId,
    bool isVendorMode = false,
  }) {
    final booking = bookedSeats[seatNumber];
    if (isVendorMode) {
      return booking != null
          ? SeatVisualState.bookedOther
          : SeatVisualState.available;
    }

    if (booking != null) {
      if (currentUserId != null && booking.userId == currentUserId) {
        return SeatVisualState.ownedByCurrentUser;
      }
      return SeatVisualState.bookedOther;
    }

    if (selectedSeats.contains(seatNumber)) {
      return SeatVisualState.selected;
    }
    return SeatVisualState.available;
  }

  static bool isSeatTappable({
    required SeatVisualState state,
    required bool isVendorMode,
    required bool hasHandler,
  }) {
    if (!hasHandler) return false;
    if (isVendorMode) {
      return state == SeatVisualState.bookedOther;
    }
    return state == SeatVisualState.available ||
        state == SeatVisualState.selected;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1F2937),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'STAGE  -  47 SEATS',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            const double gap = 3.5;
            const double rowLabelWidth = 14.0;
            const double rowLabelGap = 4.0;
            final double maxW = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 360.0;
            final double seatsAreaWidth = maxW - rowLabelWidth - rowLabelGap;
            final double tileSize =
                ((seatsAreaWidth - (ArenaSeatLayout.columns - 1) * gap) /
                        ArenaSeatLayout.columns)
                    .clamp(18.0, 38.0);

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var row = 0; row < ArenaSeatLayout.rows; row++) ...[
                  if (row > 0) const SizedBox(height: gap + 2.5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: rowLabelWidth,
                        child: Text(
                          _rowLabels[row],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      ),
                      const SizedBox(width: rowLabelGap),
                      for (var col = 0;
                          col < ArenaSeatLayout.columns;
                          col++) ...[
                        if (col > 0) const SizedBox(width: gap),
                        _buildCell(
                          context: context,
                          seatNumber: _grid[row][col],
                          tileSize: tileSize,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildCell({
    required BuildContext context,
    required int? seatNumber,
    required double tileSize,
  }) {
    if (seatNumber == null) {
      return SizedBox(width: tileSize, height: tileSize);
    }

    final customBuilder = seatBuilder;
    if (customBuilder != null) {
      return customBuilder(context, seatNumber, tileSize);
    }

    final state = resolveSeatState(
      seatNumber: seatNumber,
      bookedSeats: bookedSeats,
      selectedSeats: selectedSeats,
      currentUserId: currentUserId,
      isVendorMode: isVendorMode,
    );
    final tappable = isSeatTappable(
      state: state,
      isVendorMode: isVendorMode,
      hasHandler: onSeatTap != null,
    );

    return ArenaSeatTile(
      key: ValueKey<String>('arena_seat_$seatNumber'),
      seatNumber: seatNumber,
      state: state,
      tappable: tappable,
      tileSize: tileSize,
      onTap: tappable ? () => onSeatTap?.call(seatNumber) : null,
    );
  }
}

class ArenaSeatTile extends StatelessWidget {
  const ArenaSeatTile({
    super.key,
    required this.seatNumber,
    required this.state,
    required this.tappable,
    required this.tileSize,
    this.onTap,
  });

  final int seatNumber;
  final SeatVisualState state;
  final bool tappable;
  final double tileSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color fillColor;
    final Color borderColor;
    final Color textColor;
    final String semanticStatus;

    switch (state) {
      case SeatVisualState.available:
        fillColor = ArenaTheme.seatAvailableFill;
        borderColor = ArenaTheme.seatAvailableBorder;
        textColor = const Color(0xFF1F2937);
        semanticStatus = 'Available';
      case SeatVisualState.bookedOther:
        fillColor = ArenaTheme.seatBookedOtherFill;
        borderColor = ArenaTheme.seatBookedOtherBorder;
        textColor = Colors.white;
        semanticStatus = 'Booked';
      case SeatVisualState.selected:
        fillColor = ArenaTheme.seatSelectedFill;
        borderColor = ArenaTheme.seatSelectedBorder;
        textColor = Colors.white;
        semanticStatus = 'Selected';
      case SeatVisualState.ownedByCurrentUser:
        fillColor = ArenaTheme.seatOwnedByUserFill;
        borderColor = ArenaTheme.seatOwnedByUserBorder;
        textColor = Colors.white;
        semanticStatus = 'Your booked seat';
    }

    final fontSize = (tileSize * 0.36).clamp(8.5, 12.5);

    return RepaintBoundary(
      child: Semantics(
        button: tappable,
        enabled: tappable,
        label: 'Seat $seatNumber, $semanticStatus',
        child: GestureDetector(
          onTap: tappable
              ? () {
                  HapticFeedback.selectionClick();
                  onTap?.call();
                }
              : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: tileSize,
            height: tileSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: borderColor,
                width: state == SeatVisualState.selected ? 1.6 : 1.0,
              ),
            ),
            child: Text(
              '$seatNumber',
              style: TextStyle(
                color: textColor,
                fontSize: fontSize,
                fontWeight: state == SeatVisualState.available
                    ? FontWeight.w500
                    : FontWeight.w700,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
