import 'package:arena_core/arena_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/vendor_notifications_cubit.dart';
import '../cubits/vendor_shows_cubit.dart';
import 'add_show_screen.dart';
import 'vendor_notifications_screen.dart';
import 'vendor_show_detail_screen.dart';

class VendorHomeScreen extends StatelessWidget {
  const VendorHomeScreen({super.key});

  Future<void> _confirmDeleteShow(BuildContext context, ShowModel show) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete show?'),
        content: Text(
          'Remove "${show.title}" and all of its time slots?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await context.read<VendorShowsCubit>().deleteShow(show);
  }

  @override
  Widget build(BuildContext context) {
    final showRepo = context.read<ShowRepository>();

    return MultiBlocListener(
      listeners: [
        BlocListener<VendorNotificationsCubit, VendorNotificationsState>(
          listenWhen: (previous, current) =>
              previous.bannerHapticSeq != current.bannerHapticSeq,
          listener: (_, __) {
            HapticFeedback.mediumImpact();
          },
        ),
        BlocListener<VendorNotificationsCubit, VendorNotificationsState>(
          listenWhen: (previous, current) =>
              current.pendingNavigationTarget != null &&
              previous.pendingNavigationTarget !=
                  current.pendingNavigationTarget,
          listener: (context, state) {
            final target = state.pendingNavigationTarget!;
            context.read<VendorNotificationsCubit>().clearNavigationTarget();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => VendorShowDetailScreen(
                  showId: target.showId,
                  initialSlotId: target.slotId,
                ),
              ),
            );
          },
        ),
        BlocListener<VendorShowsCubit, VendorShowsState>(
          listenWhen: (previous, current) =>
              previous.feedbackSeq != current.feedbackSeq &&
              current.feedbackMessage != null,
          listener: (context, state) {
            final message = state.feedbackMessage!;
            context.read<VendorShowsCubit>().clearFeedback();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(message)),
            );
          },
        ),
      ],
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Arena Vendor',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
          ),
          actions: [
            BlocSelector<VendorNotificationsCubit, VendorNotificationsState,
                int>(
              selector: (state) => state.unreadCount,
              builder: (context, unreadCount) {
                return IconButton(
                  tooltip: 'Notifications',
                  onPressed: () {
                    context.read<VendorNotificationsCubit>().dismissBanner();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const VendorNotificationsScreen(),
                      ),
                    );
                  },
                  icon: Badge(
                    isLabelVisible: unreadCount > 0,
                    label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                    child: const Icon(Icons.notifications_none_rounded),
                  ),
                );
              },
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          children: [
            BlocSelector<VendorNotificationsCubit, VendorNotificationsState,
                BookingEvent?>(
              selector: (state) => state.latestBannerEvent,
              builder: (context, latestBannerEvent) {
                if (latestBannerEvent == null) return const SizedBox.shrink();
                return _BookingAlertBar(
                  event: latestBannerEvent,
                  onViewSeats: () {
                    context.read<VendorNotificationsCubit>().dismissBanner();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VendorShowDetailScreen(
                          showId: latestBannerEvent.showId,
                          initialSlotId: latestBannerEvent.slotId,
                        ),
                      ),
                    );
                  },
                  onDismiss: () =>
                      context.read<VendorNotificationsCubit>().dismissBanner(),
                );
              },
            ),
            Expanded(
              child: BlocBuilder<VendorShowsCubit, VendorShowsState>(
                buildWhen: (previous, current) =>
                    previous.isLoading != current.isLoading ||
                    previous.errorMessage != current.errorMessage ||
                    previous.collection.orderedIds !=
                        current.collection.orderedIds,
                builder: (context, state) {
                  if (state.isLoading && state.collection.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state.errorMessage != null && state.collection.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Could not load shows. Check your connection.\n${state.errorMessage}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  final showIds = state.collection.orderedIds;
                  if (showIds.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.event_seat_outlined,
                              size: 48,
                              color: Color(0xFF9CA3AF),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'No shows yet',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Add a stunt show or esports tournament with up to 5 daily time slots.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFF6B7280)),
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const AddShowScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Add Show'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                    itemCount: showIds.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final showId = showIds[index];
                      return BlocSelector<VendorShowsCubit, VendorShowsState,
                          ({ShowModel? show, bool isDeleting})>(
                        key: ValueKey<String>(showId),
                        selector: (s) => (
                          show: s.collection[showId],
                          isDeleting: s.deletingShowId == showId,
                        ),
                        builder: (context, item) {
                          final show = item.show;
                          if (show == null) return const SizedBox.shrink();
                          return _VendorShowCard(
                            show: show,
                            isDeleting: item.isDeleting,
                            showRepository: showRepo,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      VendorShowDetailScreen(showId: show.id),
                                ),
                              );
                            },
                            onDelete: () => _confirmDeleteShow(context, show),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AddShowScreen(),
              ),
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('Add Show'),
        ),
      ),
    );
  }
}

class _BookingAlertBar extends StatelessWidget {
  const _BookingAlertBar({
    required this.event,
    required this.onViewSeats,
    required this.onDismiss,
  });

  final BookingEvent event;
  final VoidCallback onViewSeats;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: primary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  event.notificationTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              InkWell(
                onTap: onDismiss,
                child: const Icon(Icons.close, color: Colors.white70, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            event.notificationBody,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                event.customerName,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: primary,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: onViewSeats,
                child: const Text(
                  'View Seats',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VendorShowCard extends StatelessWidget {
  const _VendorShowCard({
    required this.show,
    required this.isDeleting,
    required this.showRepository,
    required this.onTap,
    required this.onDelete,
  });

  final ShowModel show;
  final bool isDeleting;
  final ShowRepository showRepository;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat.yMMMd().format(show.showDate);
    final occupancy =
        show.totalCapacity > 0 ? show.totalBookedSeats / show.totalCapacity : 0.0;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShowImageView(
              imageBase64: show.imageBase64,
              showId: show.id,
              cachedImageLookup: showRepository.getCachedShowImage,
              imageLoader: (id) => showRepository.fetchShowImage(
                id,
                inlineFallback: show.imageBase64,
              ),
              width: double.infinity,
              height: 155,
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              show.title,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF111827),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$dateText  |  ${show.slotCount} ${show.slotCount == 1 ? 'session' : 'sessions'}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF6B7280),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete show',
                        visualDensity: VisualDensity.compact,
                        icon: isDeleting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(
                                Icons.delete_outline,
                                color: Theme.of(context).colorScheme.error,
                                size: 20,
                              ),
                        onPressed: isDeleting ? null : onDelete,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    show.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${show.totalBookedSeats} / ${show.totalCapacity} seats booked',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF111827),
                        ),
                      ),
                      Text(
                        '${(occupancy * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: occupancy.clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: const Color(0xFFE5E7EB),
                    ),
                  ),
                  if (show.slotPreviews.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: show.slotPreviews
                          .map(
                            (slot) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                slot.label,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF374151),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
