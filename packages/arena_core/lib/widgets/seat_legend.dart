import 'package:material_ui/material_ui.dart';

import '../theme/arena_theme.dart';

class SeatLegend extends StatelessWidget {
  const SeatLegend({
    super.key,
    this.isVendorMode = false,
  });

  final bool isVendorMode;

  @override
  Widget build(BuildContext context) {
    final items = isVendorMode
        ? const [
            _LegendItem(
              label: 'Available',
              fill: ArenaTheme.seatAvailableFill,
              border: ArenaTheme.seatAvailableBorder,
            ),
            _LegendItem(
              label: 'Booked',
              fill: ArenaTheme.seatBookedOtherFill,
              border: ArenaTheme.seatBookedOtherBorder,
            ),
          ]
        : const [
            _LegendItem(
              label: 'Available',
              fill: ArenaTheme.seatAvailableFill,
              border: ArenaTheme.seatAvailableBorder,
            ),
            _LegendItem(
              label: 'Booked',
              fill: ArenaTheme.seatBookedOtherFill,
              border: ArenaTheme.seatBookedOtherBorder,
            ),
            _LegendItem(
              label: 'Selected',
              fill: ArenaTheme.seatSelectedFill,
              border: ArenaTheme.seatSelectedBorder,
            ),
            _LegendItem(
              label: 'Yours',
              fill: ArenaTheme.seatOwnedByUserFill,
              border: ArenaTheme.seatOwnedByUserBorder,
            ),
          ];

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 8,
      children: items,
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.fill,
    required this.border,
  });

  final String label;
  final Color fill;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: border, width: 1),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF4B5563),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
