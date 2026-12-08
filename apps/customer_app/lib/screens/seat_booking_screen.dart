import 'package:arena_core/arena_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/auth_cubit.dart';
import '../cubits/seat_booking_cubit.dart';

class SeatBookingScreen extends StatelessWidget {
  const SeatBookingScreen({
    super.key,
    required this.showId,
    required this.showTitle,
    required this.initialSlotId,
  });

  final String showId;
  final String showTitle;
  final String initialSlotId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SeatBookingCubit>(
      create: (ctx) => SeatBookingCubit(
        showRepository: ctx.read<ShowRepository>(),
        bookingRepository: ctx.read<BookingRepository>(),
        showId: showId,
        initialSlotId: initialSlotId,
      ),
      child: _SeatBookingView(showTitle: showTitle),
    );
  }
}

class _SeatBookingView extends StatelessWidget {
  const _SeatBookingView({required this.showTitle});

  final String showTitle;

  Future<void> _showBookingConfirmedDialog(
    BuildContext context,
    BookingEvent event,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Color(0xFF16A34A)),
            SizedBox(width: 8),
            Text('Booking Confirmed'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.showTitle,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              event.slotLabel,
              style: const TextStyle(color: Color(0xFF4B5563)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: event.seatNumbers
                  .map(
                    (seat) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Seat #$seat',
                        style: const TextStyle(
                          color: Color(0xFF166534),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleConfirmBooking(BuildContext context) async {
    final authCubit = context.read<AuthCubit>();
    final seatCubit = context.read<SeatBookingCubit>();
    final customer = await authCubit.ensureCurrentUser();

    if (customer == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in again before booking.')),
      );
      return;
    }

    await seatCubit.submitBooking(customer);
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.select<AuthCubit, String?>(
      (cubit) => cubit.state.user?.uid,
    );

    return MultiBlocListener(
      listeners: [
        BlocListener<SeatBookingCubit, SeatBookingState>(
          listenWhen: (previous, current) =>
              previous.conflictHapticSeq != current.conflictHapticSeq,
          listener: (_, __) {
            HapticFeedback.heavyImpact();
          },
        ),
        BlocListener<SeatBookingCubit, SeatBookingState>(
          listenWhen: (previous, current) =>
              current.confirmedBooking != null &&
              previous.confirmedBooking != current.confirmedBooking,
          listener: (context, state) async {
            final event = state.confirmedBooking!;
            HapticFeedback.mediumImpact();
            context.read<SeatBookingCubit>().clearConfirmedBooking();
            await _showBookingConfirmedDialog(context, event);
          },
        ),
      ],
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            showTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: Column(
          children: [
            BlocSelector<SeatBookingCubit, SeatBookingState,
                ({List<String> slotIds, String activeSlotId})>(
              selector: (state) => (
                slotIds: state.slots.orderedIds,
                activeSlotId: state.activeSlotId,
              ),
              builder: (context, data) {
                if (data.slotIds.isEmpty) return const SizedBox.shrink();

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      for (final slotId in data.slotIds)
                        BlocSelector<SeatBookingCubit, SeatBookingState,
                            TimeSlotModel?>(
                          key: ValueKey<String>('slot_chip_$slotId'),
                          selector: (state) => state.slots[slotId],
                          builder: (context, slot) {
                            if (slot == null) return const SizedBox.shrink();
                            final isActive = slot.id == data.activeSlotId;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                selected: isActive,
                                label: Text(
                                  '${slot.label} (${slot.availableCount} left)',
                                ),
                                onSelected: (_) => context
                                    .read<SeatBookingCubit>()
                                    .switchSlot(slot.id),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
            BlocSelector<SeatBookingCubit, SeatBookingState, String?>(
              selector: (state) => state.conflictNotice,
              builder: (context, conflictNotice) {
                if (conflictNotice == null) return const SizedBox.shrink();
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 18,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          conflictNotice,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color:
                                Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => context
                            .read<SeatBookingCubit>()
                            .dismissConflictNotice(),
                      ),
                    ],
                  ),
                );
              },
            ),
            Expanded(
              child: BlocSelector<
                  SeatBookingCubit,
                  SeatBookingState,
                  ({
                    bool isLoading,
                    bool slotDeleted,
                    String? streamError,
                    bool hasSlot,
                    String? slotLabel,
                    int availableCount,
                    int totalSeats,
                    bool isSoldOut,
                  })>(
                selector: (state) {
                  final slot = state.activeSlot;
                  return (
                    isLoading: state.isLoading,
                    slotDeleted: state.slotDeleted,
                    streamError: state.streamError,
                    hasSlot: slot != null,
                    slotLabel: slot?.label,
                    availableCount: slot?.availableCount ?? 0,
                    totalSeats: slot?.totalSeats ?? ArenaConstants.totalSeats,
                    isSoldOut: slot?.isSoldOut ?? false,
                  );
                },
                builder: (context, meta) {
                  if (meta.isLoading && !meta.hasSlot) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (meta.slotDeleted) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.event_busy, size: 48),
                            const SizedBox(height: 12),
                            const Text(
                              'This show is no longer available.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Back'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (meta.streamError != null && !meta.hasSlot) {
                    return Center(child: Text('Error: ${meta.streamError}'));
                  }

                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    meta.slotLabel ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${meta.availableCount} / ${meta.totalSeats} available',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                    color: meta.isSoldOut
                                        ? Theme.of(context).colorScheme.error
                                        : const Color(0xFF15803D),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ArenaSeatGrid(
                              seatBuilder: (context, seatNumber, tileSize) {
                                return BlocSelector<SeatBookingCubit,
                                    SeatBookingState, SeatVisualState>(
                                  key: ValueKey<String>(
                                    'seat_selector_$seatNumber',
                                  ),
                                  selector: (state) {
                                    final bookedSeats =
                                        state.activeSlot?.seats ??
                                            const <int, SeatBooking>{};
                                    return ArenaSeatGrid.resolveSeatState(
                                      seatNumber: seatNumber,
                                      bookedSeats: bookedSeats,
                                      selectedSeats: state.selectedSeats,
                                      currentUserId: currentUserId,
                                    );
                                  },
                                  builder: (context, visualState) {
                                    final tappable =
                                        ArenaSeatGrid.isSeatTappable(
                                      state: visualState,
                                      isVendorMode: false,
                                      hasHandler: true,
                                    );
                                    return ArenaSeatTile(
                                      key: ValueKey<String>(
                                        'arena_seat_$seatNumber',
                                      ),
                                      seatNumber: seatNumber,
                                      state: visualState,
                                      tappable: tappable,
                                      tileSize: tileSize,
                                      onTap: tappable
                                          ? () => context
                                              .read<SeatBookingCubit>()
                                              .toggleSeat(seatNumber)
                                          : null,
                                    );
                                  },
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            const SeatLegend(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            BlocSelector<
                SeatBookingCubit,
                SeatBookingState,
                ({
                  bool visible,
                  List<int> selected,
                  bool isSubmitting,
                })>(
              selector: (state) => (
                visible: state.activeSlot != null && !state.slotDeleted,
                selected: state.sortedSelectedSeats,
                isSubmitting: state.isSubmitting,
              ),
              builder: (context, bar) {
                if (!bar.visible) return const SizedBox.shrink();
                final selected = bar.selected;
                return Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selected.isEmpty
                                    ? 'Select available seats'
                                    : '${selected.length} ${selected.length == 1 ? 'seat' : 'seats'} selected',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              if (selected.isNotEmpty)
                                Text(
                                  selected.map((s) => '#$s').join(', '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF15803D),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton(
                          onPressed: selected.isEmpty || bar.isSubmitting
                              ? null
                              : () => _handleConfirmBooking(context),
                          child: bar.isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Book Seats',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
