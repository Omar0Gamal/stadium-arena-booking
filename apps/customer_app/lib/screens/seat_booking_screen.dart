import 'package:arena_core/arena_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/auth_controller.dart';
import '../controllers/seat_booking_controller.dart';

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
    return ChangeNotifierProvider<SeatBookingController>(
      create: (ctx) => SeatBookingController(
        showRepository: ctx.read<ShowRepository>(),
        bookingRepository: ctx.read<BookingRepository>(),
        showId: showId,
        initialSlotId: initialSlotId,
      ),
      child: _SeatBookingView(showId: showId, showTitle: showTitle),
    );
  }
}

class _SeatBookingView extends StatelessWidget {
  const _SeatBookingView({
    required this.showId,
    required this.showTitle,
  });

  final String showId;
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

  Future<void> _handleConfirmBooking(
    BuildContext context,
    SeatBookingController controller,
  ) async {
    final authController = context.read<AuthController>();
    final customer =
        authController.currentUser ?? await authController.loadCurrentUser();

    if (customer == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in again before booking.')),
      );
      return;
    }

    final event = await controller.submitBooking(customer);
    if (!context.mounted) return;

    if (event != null) {
      await _showBookingConfirmedDialog(context, event);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showRepo = context.read<ShowRepository>();
    final controller = context.watch<SeatBookingController>();
    final currentUserId =
        context.watch<AuthController>().currentUser?.uid ??
            context.read<AuthRepository>().currentFirebaseUser?.uid;

    final slot = controller.slot;
    final selected = controller.sortedSelectedSeats;

    return Scaffold(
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
          StreamBuilder<List<TimeSlotModel>>(
            stream: showRepo.watchSlots(showId),
            builder: (context, slotsSnap) {
              final slots = slotsSnap.data ?? const <TimeSlotModel>[];
              if (slots.isEmpty) return const SizedBox.shrink();

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: slots.map((s) {
                    final isActive = s.id == controller.slotId;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: isActive,
                        label: Text('${s.label} (${s.availableCount} left)'),
                        onSelected: (_) => controller.switchSlot(s.id),
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          ),
          if (controller.conflictNotice != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                      controller.conflictNotice!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: controller.dismissConflictNotice,
                  ),
                ],
              ),
            ),
          Expanded(
            child: controller.loadingSlot && slot == null
                ? const Center(child: CircularProgressIndicator())
                : controller.slotDeleted
                    ? Center(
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
                      )
                    : controller.streamError != null && slot == null
                        ? Center(
                            child: Text('Error: ${controller.streamError}'),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            slot!.label,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${slot.availableCount} / ${slot.totalSeats} available',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                            color: slot.isSoldOut
                                                ? Theme.of(context)
                                                    .colorScheme
                                                    .error
                                                : const Color(0xFF15803D),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    ArenaSeatGrid(
                                      bookedSeats: slot.seats,
                                      selectedSeats: controller.selectedSeats,
                                      currentUserId: currentUserId,
                                      onSeatTap: controller.toggleSeat,
                                    ),
                                    const SizedBox(height: 16),
                                    const SeatLegend(),
                                  ],
                                ),
                              ),
                            ),
                          ),
          ),
          if (slot != null && !controller.slotDeleted)
            Container(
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
                      onPressed: selected.isEmpty || controller.isSubmitting
                          ? null
                          : () => _handleConfirmBooking(context, controller),
                      child: controller.isSubmitting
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
            ),
        ],
      ),
    );
  }
}
