import 'package:arena_core/arena_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/vendor_show_detail_cubit.dart';

class VendorShowDetailScreen extends StatelessWidget {
  const VendorShowDetailScreen({
    super.key,
    required this.showId,
    this.initialSlotId,
  });

  final String showId;
  final String? initialSlotId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<VendorShowDetailCubit>(
      create: (ctx) => VendorShowDetailCubit(
        showRepository: ctx.read<ShowRepository>(),
        showId: showId,
        initialSlotId: initialSlotId,
      ),
      child: const _VendorShowDetailView(),
    );
  }
}

class _VendorShowDetailView extends StatelessWidget {
  const _VendorShowDetailView();

  void _showSeatInfoDialog(
    BuildContext context,
    int seatNumber,
    SeatBooking booking,
  ) {
    final bookedTime = booking.bookedAt.millisecondsSinceEpoch == 0
        ? 'Just now'
        : DateFormat.yMMMd().add_jm().format(booking.bookedAt);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Seat #$seatNumber'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow(label: 'Name', value: booking.userName),
            const SizedBox(height: 6),
            _DetailRow(label: 'Email', value: booking.userEmail),
            const SizedBox(height: 6),
            _DetailRow(label: 'Time', value: bookedTime),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showRepo = context.read<ShowRepository>();

    return BlocBuilder<VendorShowDetailCubit, VendorShowDetailState>(
      buildWhen: (previous, current) =>
          previous.isLoadingShow != current.isLoadingShow ||
          previous.show != current.show,
      builder: (context, showState) {
        if (showState.isLoadingShow && showState.show == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final show = showState.show;
        if (show == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Show Details')),
            body: const Center(child: Text('This show was deleted.')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              show.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: BlocBuilder<VendorShowDetailCubit, VendorShowDetailState>(
            buildWhen: (previous, current) =>
                previous.isLoadingSlots != current.isLoadingSlots ||
                previous.slots.orderedIds != current.slots.orderedIds ||
                previous.effectiveSlotId != current.effectiveSlotId,
            builder: (context, slotsState) {
              if (slotsState.isLoadingSlots && slotsState.slots.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              final slotIds = slotsState.slots.orderedIds;
              if (slotIds.isEmpty) {
                return const Center(child: Text('No time slots found.'));
              }

              final effectiveSlotId = slotsState.effectiveSlotId!;

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                children: [
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShowImageView(
                          imageBase64: show.imageBase64,
                          showId: show.id,
                          cachedImageLookup: showRepo.getCachedShowImage,
                          imageLoader: (id) => showRepo.fetchShowImage(
                            id,
                            inlineFallback: show.imageBase64,
                          ),
                          width: double.infinity,
                          height: 170,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                show.title,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${DateFormat.yMMMMd().format(show.showDate)}  |  '
                                '${show.totalBookedSeats}/${show.totalCapacity} booked',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF4B5563),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                show.description,
                                style:
                                    const TextStyle(color: Color(0xFF374151)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Time Slots',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final slotId in slotIds)
                        BlocSelector<VendorShowDetailCubit,
                            VendorShowDetailState, TimeSlotModel?>(
                          key: ValueKey<String>('vendor_slot_chip_$slotId'),
                          selector: (s) => s.slots[slotId],
                          builder: (context, slot) {
                            if (slot == null) return const SizedBox.shrink();
                            return ChoiceChip(
                              selected: slot.id == effectiveSlotId,
                              label: Text(
                                '${slot.label} (${slot.bookedCount}/${slot.totalSeats})',
                              ),
                              onSelected: (_) => context
                                  .read<VendorShowDetailCubit>()
                                  .selectSlot(slot.id),
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _ActiveSlotSeatPanel(
                    slotId: effectiveSlotId,
                    onSeatInspect: (seatNum, booking) =>
                        _showSeatInfoDialog(context, seatNum, booking),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _ActiveSlotSeatPanel extends StatelessWidget {
  const _ActiveSlotSeatPanel({
    required this.slotId,
    required this.onSeatInspect,
  });

  final String slotId;
  final void Function(int seatNum, SeatBooking booking) onSeatInspect;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<VendorShowDetailCubit, VendorShowDetailState,
        TimeSlotModel?>(
      selector: (state) => state.slots[slotId],
      builder: (context, activeSlot) {
        if (activeSlot == null) return const SizedBox.shrink();
        final bookedSeatNums = activeSlot.sortedBookedSeats;
        final slotRatio = activeSlot.totalSeats > 0
            ? activeSlot.bookedCount / activeSlot.totalSeats
            : 0.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            activeSlot.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Text(
                          '${activeSlot.bookedCount} / ${activeSlot.totalSeats} booked',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: slotRatio.clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: const Color(0xFFE5E7EB),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ArenaSeatGrid(
                      seatBuilder: (context, seatNumber, tileSize) {
                        return BlocSelector<VendorShowDetailCubit,
                            VendorShowDetailState, SeatBooking?>(
                          key: ValueKey<String>(
                            'vendor_seat_selector_$seatNumber',
                          ),
                          selector: (state) =>
                              state.slots[slotId]?.seats[seatNumber],
                          builder: (context, booking) {
                            final visualState = booking != null
                                ? SeatVisualState.bookedOther
                                : SeatVisualState.available;
                            final tappable = booking != null;
                            return ArenaSeatTile(
                              key: ValueKey<String>('arena_seat_$seatNumber'),
                              seatNumber: seatNumber,
                              state: visualState,
                              tappable: tappable,
                              tileSize: tileSize,
                              onTap: tappable
                                  ? () => onSeatInspect(seatNumber, booking)
                                  : null,
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    const SeatLegend(isVendorMode: true),
                    const SizedBox(height: 6),
                    const Text(
                      'Tap a booked seat to see who reserved it.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Booked Seats (${bookedSeatNums.length})',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (bookedSeatNums.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'No seats booked yet for this session.',
                    style: TextStyle(color: Color(0xFF6B7280)),
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < bookedSeatNums.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      Builder(
                        builder: (context) {
                          final seatNum = bookedSeatNums[i];
                          final booking = activeSlot.seats[seatNum]!;
                          final timeLabel =
                              booking.bookedAt.millisecondsSinceEpoch == 0
                                  ? 'Just now'
                                  : DateFormat.jm().format(booking.bookedAt);
                          return ListTile(
                            key: ValueKey<String>('booked_seat_$seatNum'),
                            dense: true,
                            leading: Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '#$seatNum',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Text(
                              booking.userName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(booking.userEmail),
                            trailing: Text(
                              timeLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 56,
          child: Text(
            '$label:',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF4B5563),
            ),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    );
  }
}
