import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/vendor_notification_service.dart';

typedef NotificationNavigationTarget = ({String showId, String slotId});

class VendorNotificationsState extends Equatable {
  VendorNotificationsState({
    this.collection = const OrderedCollection<BookingEvent>(),
    DateTime? lastReadAt,
    this.isLoading = true,
    this.errorMessage,
    this.latestBannerEvent,
    this.bannerHapticSeq = 0,
    this.pendingNavigationTarget,
  }) : lastReadAt = lastReadAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  final OrderedCollection<BookingEvent> collection;
  final DateTime lastReadAt;
  final bool isLoading;
  final String? errorMessage;
  final BookingEvent? latestBannerEvent;
  final int bannerHapticSeq;
  final NotificationNavigationTarget? pendingNavigationTarget;

  int get unreadCount =>
      collection.items.where((e) => e.createdAt.isAfter(lastReadAt)).length;

  VendorNotificationsState copyWith({
    OrderedCollection<BookingEvent>? collection,
    DateTime? lastReadAt,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    BookingEvent? latestBannerEvent,
    bool clearBanner = false,
    int? bannerHapticSeq,
    NotificationNavigationTarget? pendingNavigationTarget,
    bool clearNavigationTarget = false,
  }) {
    return VendorNotificationsState(
      collection: collection ?? this.collection,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      latestBannerEvent: clearBanner
          ? null
          : (latestBannerEvent ?? this.latestBannerEvent),
      bannerHapticSeq: bannerHapticSeq ?? this.bannerHapticSeq,
      pendingNavigationTarget: clearNavigationTarget
          ? null
          : (pendingNavigationTarget ?? this.pendingNavigationTarget),
    );
  }

  @override
  List<Object?> get props => [
        collection,
        lastReadAt,
        isLoading,
        errorMessage,
        latestBannerEvent,
        bannerHapticSeq,
        pendingNavigationTarget,
      ];
}

class VendorNotificationsCubit extends Cubit<VendorNotificationsState> {
  VendorNotificationsCubit({
    required BookingRepository bookingRepository,
    VendorNotificationService? notificationService,
    int maxSeenIds = 500,
  })  : _bookingRepository = bookingRepository,
        _notificationService = notificationService,
        _seenIds = BoundedIdCache(maxEntries: maxSeenIds),
        super(VendorNotificationsState());

  static const String _lastReadKey = 'vendor_last_read_notification_ms';

  final BookingRepository _bookingRepository;
  final VendorNotificationService? _notificationService;
  final BoundedIdCache _seenIds;

  StreamSubscription<List<DocumentDelta<BookingEvent>>>? _eventsSub;
  StreamSubscription<NotificationNavigationTarget>? _tapSub;
  bool _started = false;
  bool _initialSyncDone = false;

  Future<void> start() async {
    if (_started || isClosed) return;
    _started = true;

    var resolvedLastRead = DateTime.fromMillisecondsSinceEpoch(0);
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedMs = prefs.getInt(_lastReadKey);
      if (savedMs != null) {
        resolvedLastRead = DateTime.fromMillisecondsSinceEpoch(savedMs);
      } else {
        resolvedLastRead = DateTime.now();
        await prefs.setInt(
          _lastReadKey,
          resolvedLastRead.millisecondsSinceEpoch,
        );
      }
    } catch (_) {
      resolvedLastRead = DateTime.now();
    }

    if (isClosed) return;
    emit(state.copyWith(lastReadAt: resolvedLastRead));

    await _eventsSub?.cancel();
    _eventsSub = _bookingRepository
        .watchBookingEvents(
          limit: 50,
          onInitialEmpty: _handleInitialEmpty,
        )
        .listen(
          _handleDeltas,
          onError: _handleError,
        );

    await _tapSub?.cancel();
    _tapSub = _notificationService?.onNotificationTap.listen((target) {
      if (isClosed) return;
      emit(state.copyWith(pendingNavigationTarget: target));
    });
  }

  void _handleInitialEmpty() {
    if (isClosed) return;
    _initialSyncDone = true;
    emit(state.copyWith(isLoading: false, clearError: true));
  }

  void _handleDeltas(List<DocumentDelta<BookingEvent>> deltas) {
    if (isClosed) return;
    final nextCollection = applyDocumentDeltas(state.collection, deltas);

    if (!_initialSyncDone) {
      _initialSyncDone = true;
      for (final delta in deltas) {
        if (delta.type != CollectionChangeType.removed) {
          _seenIds.add(delta.id);
        }
      }
      emit(
        state.copyWith(
          collection: nextCollection,
          isLoading: false,
          clearError: true,
        ),
      );
      return;
    }

    BookingEvent? latestAdded;
    for (final delta in deltas) {
      if (delta.type == CollectionChangeType.added &&
          delta.data != null &&
          _seenIds.add(delta.id)) {
        final event = delta.data!;
        latestAdded = event;
        unawaited(_notificationService?.showBookingNotification(event));
      }
    }

    emit(
      state.copyWith(
        collection: nextCollection,
        isLoading: false,
        clearError: true,
        latestBannerEvent: latestAdded,
        bannerHapticSeq: latestAdded != null
            ? state.bannerHapticSeq + 1
            : state.bannerHapticSeq,
      ),
    );
  }

  void _handleError(Object error) {
    if (isClosed) return;
    emit(
      state.copyWith(
        isLoading: false,
        errorMessage: error.toString(),
      ),
    );
  }

  void dismissBanner() {
    if (state.latestBannerEvent != null) {
      emit(state.copyWith(clearBanner: true));
    }
  }

  void clearNavigationTarget() {
    if (state.pendingNavigationTarget != null) {
      emit(state.copyWith(clearNavigationTarget: true));
    }
  }

  Future<void> markAllAsRead() async {
    final nextLastRead = DateTime.now().add(const Duration(seconds: 1));
    if (!isClosed) {
      emit(
        state.copyWith(
          lastReadAt: nextLastRead,
          clearBanner: true,
        ),
      );
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastReadKey, nextLastRead.millisecondsSinceEpoch);
    } catch (_) {
      // Ignore storage errors if preferences are unavailable.
    }
  }

  @override
  Future<void> close() async {
    await _eventsSub?.cancel();
    await _tapSub?.cancel();
    return super.close();
  }
}
