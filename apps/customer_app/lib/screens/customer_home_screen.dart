import 'package:arena_core/arena_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/auth_cubit.dart';
import '../cubits/shows_cubit.dart';
import 'customer_show_detail_screen.dart';
import 'my_tickets_screen.dart';

class CustomerHomeScreen extends StatelessWidget {
  const CustomerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ShowsCubit>(
      create: (ctx) => ShowsCubit(showRepository: ctx.read<ShowRepository>()),
      child: const _CustomerHomeView(),
    );
  }
}

class _CustomerHomeView extends StatefulWidget {
  const _CustomerHomeView();

  @override
  State<_CustomerHomeView> createState() => _CustomerHomeViewState();
}

class _CustomerHomeViewState extends State<_CustomerHomeView> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('Sign out of your account?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (shouldLogout == true && context.mounted) {
      await context.read<AuthCubit>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final showRepo = context.read<ShowRepository>();

    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Arena Tickets',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
              ),
              BlocSelector<AuthCubit, AuthState, String>(
                selector: (state) => state.user?.email ?? '',
                builder: (context, displayEmail) {
                  if (displayEmail.isEmpty) return const SizedBox.shrink();
                  return Text(
                    displayEmail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF6B7280),
                    ),
                  );
                },
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'My Tickets',
              icon: const Icon(Icons.confirmation_number_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MyTicketsScreen(),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Log Out',
              icon: const Icon(Icons.logout_rounded),
              onPressed: () => _confirmLogout(context),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: BlocSelector<ShowsCubit, ShowsState, bool>(
                selector: (state) => state.searchQuery.isNotEmpty,
                builder: (context, hasQuery) {
                  return TextField(
                    controller: _searchController,
                    onChanged: (value) =>
                        context.read<ShowsCubit>().updateSearchQuery(value),
                    decoration: InputDecoration(
                      hintText: 'Search shows by title',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: hasQuery
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                context.read<ShowsCubit>().clearSearch();
                              },
                            )
                          : null,
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: BlocBuilder<ShowsCubit, ShowsState>(
                buildWhen: (previous, current) =>
                    previous.isLoading != current.isLoading ||
                    previous.errorMessage != current.errorMessage ||
                    previous.hasShows != current.hasShows ||
                    previous.searchQuery != current.searchQuery ||
                    previous.filteredIds != current.filteredIds,
                builder: (context, state) {
                  if (state.isLoading && !state.hasShows) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state.errorMessage != null && !state.hasShows) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Could not load shows.\n${state.errorMessage}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  if (!state.hasShows) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.stadium_outlined,
                              size: 48,
                              color: Color(0xFF9CA3AF),
                            ),
                            SizedBox(height: 12),
                            Text(
                              'No shows available',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Shows added by arena vendors will appear here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFF6B7280)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final filteredIds = state.filteredIds;
                  if (filteredIds.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'No shows match "${state.searchQuery}".',
                          style: const TextStyle(color: Color(0xFF4B5563)),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: filteredIds.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final showId = filteredIds[index];
                      final isNewest =
                          state.searchQuery.isEmpty && index == 0;
                      return BlocSelector<ShowsCubit, ShowsState, ShowModel?>(
                        key: ValueKey<String>(showId),
                        selector: (s) => s.collection[showId],
                        builder: (context, show) {
                          if (show == null) return const SizedBox.shrink();
                          return _CustomerShowCard(
                            show: show,
                            isNewest: isNewest,
                            showRepository: showRepo,
                            onTap: () {
                              FocusManager.instance.primaryFocus?.unfocus();
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      CustomerShowDetailScreen(showId: show.id),
                                ),
                              );
                            },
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
      ),
    );
  }
}

class _CustomerShowCard extends StatelessWidget {
  const _CustomerShowCard({
    required this.show,
    required this.isNewest,
    required this.showRepository,
    required this.onTap,
  });

  final ShowModel show;
  final bool isNewest;
  final ShowRepository showRepository;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat.yMMMd().format(show.showDate);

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
              height: 165,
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
                        child: Text(
                          show.title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ),
                      if (isNewest)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'New',
                            style: TextStyle(
                              color: Color(0xFF166534),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$dateText  |  ${show.slotCount} ${show.slotCount == 1 ? 'time slot' : 'time slots'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w500,
                    ),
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
                  if (show.slotPreviews.isNotEmpty) ...[
                    const SizedBox(height: 10),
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
                  const SizedBox(height: 12),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '47 seats per session',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Book seats',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: Color(0xFF111827),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
