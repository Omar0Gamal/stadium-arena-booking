import 'package:arena_core/arena_core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'seat_booking_screen.dart';

class CustomerShowDetailScreen extends StatelessWidget {
  const CustomerShowDetailScreen({
    super.key,
    required this.showId,
  });

  final String showId;

  @override
  Widget build(BuildContext context) {
    final showRepo = context.read<ShowRepository>();

    return StreamBuilder<ShowModel?>(
      stream: showRepo.watchShow(showId),
      builder: (context, showSnap) {
        if (showSnap.connectionState == ConnectionState.waiting &&
            !showSnap.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final show = showSnap.data;
        if (show == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Show Details')),
            body: const Center(
              child: Text('This show is no longer available.'),
            ),
          );
        }

        final dateText = DateFormat.yMMMMd().format(show.showDate);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              show.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShowImageView(
                      imageBase64: show.imageBase64,
                      width: double.infinity,
                      height: 200,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            show.title,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$dateText  |  ${show.seatsPerSlot} seats per session',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF6B7280),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            show.description,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: Color(0xFF374151),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Select a Time Slot',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              StreamBuilder<List<TimeSlotModel>>(
                stream: showRepo.watchSlots(show.id),
                builder: (context, slotsSnap) {
                  if (slotsSnap.connectionState == ConnectionState.waiting &&
                      !slotsSnap.hasData) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }

                  final slots = slotsSnap.data ?? const <TimeSlotModel>[];
                  if (slots.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No time slots scheduled.'),
                      ),
                    );
                  }

                  return Column(
                    children: slots.map((slot) {
                      final soldOut = slot.isSoldOut;
                      final ratio = slot.totalSeats > 0
                          ? slot.bookedCount / slot.totalSeats
                          : 0.0;
                      final statusColor = soldOut
                          ? Theme.of(context).colorScheme.error
                          : ratio >= 0.75
                              ? Colors.orange.shade800
                              : const Color(0xFF15803D);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => SeatBookingScreen(
                                    showId: show.id,
                                    showTitle: show.title,
                                    initialSlotId: slot.id,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              slot.label,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              soldOut
                                                  ? 'Sold out (47/47)'
                                                  : '${slot.availableCount} / ${slot.totalSeats} seats available',
                                              style: TextStyle(
                                                color: statusColor,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 38),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                        ),
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => SeatBookingScreen(
                                                showId: show.id,
                                                showTitle: show.title,
                                                initialSlotId: slot.id,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Text(
                                          soldOut ? 'View' : 'Select',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: ratio.clamp(0.0, 1.0),
                                      minHeight: 5,
                                      backgroundColor: const Color(0xFFE5E7EB),
                                      color: statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
