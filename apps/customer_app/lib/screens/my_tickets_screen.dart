import 'package:arena_core/arena_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/auth_cubit.dart';
import '../cubits/my_tickets_cubit.dart';
import 'seat_booking_screen.dart';

class MyTicketsScreen extends StatelessWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.select<AuthCubit, String?>(
      (cubit) => cubit.state.user?.uid,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Tickets',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: uid == null
          ? const Center(child: Text('Sign in to view your tickets.'))
          : BlocProvider<MyTicketsCubit>(
              key: ValueKey<String>(uid),
              create: (ctx) => MyTicketsCubit(
                bookingRepository: ctx.read<BookingRepository>(),
                userId: uid,
              ),
              child: const _MyTicketsList(),
            ),
    );
  }
}

class _MyTicketsList extends StatelessWidget {
  const _MyTicketsList();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyTicketsCubit, MyTicketsState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.errorMessage != current.errorMessage ||
          previous.collection.orderedIds != current.collection.orderedIds,
      builder: (context, state) {
        if (state.isLoading && state.collection.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.errorMessage != null && state.collection.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Could not load tickets.\n${state.errorMessage}'),
            ),
          );
        }

        final bookingIds = state.collection.orderedIds;
        if (bookingIds.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.confirmation_number_outlined,
                    size: 48,
                    color: Color(0xFF9CA3AF),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No tickets yet',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Seats you book for shows will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF6B7280)),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: bookingIds.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final bookingId = bookingIds[index];
            return BlocSelector<MyTicketsCubit, MyTicketsState, BookingEvent?>(
              key: ValueKey<String>(bookingId),
              selector: (s) => s.collection[bookingId],
              builder: (context, booking) {
                if (booking == null) return const SizedBox.shrink();
                return _TicketCard(booking: booking);
              },
            );
          },
        );
      },
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.booking});

  final BookingEvent booking;

  @override
  Widget build(BuildContext context) {
    final bookedTime = booking.createdAt.millisecondsSinceEpoch == 0
        ? 'Just now'
        : DateFormat.MMMd().add_jm().format(booking.createdAt);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SeatBookingScreen(
                showId: booking.showId,
                showTitle: booking.showTitle,
                initialSlotId: booking.slotId,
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
                    child: Text(
                      booking.showTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: Color(0xFF9CA3AF),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${booking.slotLabel}  |  Booked $bookedTime',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: booking.seatNumbers
                    .map(
                      (seat) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: const Color(0xFFBBF7D0),
                          ),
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
        ),
      ),
    );
  }
}
