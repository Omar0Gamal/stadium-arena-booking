import 'package:arena_core/arena_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/vendor_notifications_cubit.dart';
import 'vendor_show_detail_screen.dart';

class VendorNotificationsScreen extends StatefulWidget {
  const VendorNotificationsScreen({super.key});

  @override
  State<VendorNotificationsScreen> createState() =>
      _VendorNotificationsScreenState();
}

class _VendorNotificationsScreenState extends State<VendorNotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<VendorNotificationsCubit>().markAllAsRead();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: BlocBuilder<VendorNotificationsCubit, VendorNotificationsState>(
        buildWhen: (previous, current) =>
            previous.isLoading != current.isLoading ||
            previous.errorMessage != current.errorMessage ||
            previous.collection.orderedIds != current.collection.orderedIds,
        builder: (context, state) {
          if (state.isLoading && state.collection.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.errorMessage != null && state.collection.isEmpty) {
            return Center(child: Text('Error: ${state.errorMessage}'));
          }

          final eventIds = state.collection.orderedIds;
          if (eventIds.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 48,
                      color: Color(0xFF9CA3AF),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No notifications yet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'New customer seat bookings will show up here.',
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
            itemCount: eventIds.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final eventId = eventIds[index];
              return BlocSelector<VendorNotificationsCubit,
                  VendorNotificationsState, BookingEvent?>(
                key: ValueKey<String>(eventId),
                selector: (s) => s.collection[eventId],
                builder: (context, event) {
                  if (event == null) return const SizedBox.shrink();
                  return _NotificationCard(event: event);
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.event});

  final BookingEvent event;

  @override
  Widget build(BuildContext context) {
    final timestamp = event.createdAt.millisecondsSinceEpoch == 0
        ? 'Just now'
        : DateFormat.MMMd().add_jm().format(event.createdAt);

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        leading: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '+${event.newlyBookedCount}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        title: Text(
          event.showTitle,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${event.slotLabel} (${event.formattedSeats})'),
              const SizedBox(height: 2),
              Text(
                'Session total: ${event.slotBookedCount}/47  |  Show total: ${event.showTotalBookedCount}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${event.customerName} (${event.customerEmail}) - $timestamp',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VendorShowDetailScreen(
                showId: event.showId,
                initialSlotId: event.slotId,
              ),
            ),
          );
        },
      ),
    );
  }
}
