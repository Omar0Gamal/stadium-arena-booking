import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VendorNotificationsController extends ChangeNotifier {
  VendorNotificationsController({
    required BookingRepository bookingRepository,
  }) : _bookingRepository = bookingRepository;

  static const String _lastReadKey = 'vendor_last_read_notification_ms';

  final BookingRepository _bookingRepository;
  StreamSubscription<List<BookingEvent>>? _sub;

  List<BookingEvent> _events = const [];
  DateTime _lastReadAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _loading = true;
  String? _error;

  List<BookingEvent> get events => _events;
  bool get loading => _loading;
  String? get error => _error;

  int get unreadCount =>
      _events.where((e) => e.createdAt.isAfter(_lastReadAt)).length;

  Future<void> start() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedMs = prefs.getInt(_lastReadKey);
      if (savedMs != null) {
        _lastReadAt = DateTime.fromMillisecondsSinceEpoch(savedMs);
      } else {
        _lastReadAt = DateTime.now();
        await prefs.setInt(_lastReadKey, _lastReadAt.millisecondsSinceEpoch);
      }
    } catch (_) {
      _lastReadAt = DateTime.now();
    }

    _sub = _bookingRepository.watchBookingEvents(limit: 50).listen(
      (events) {
        _events = events;
        _loading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object err) {
        _loading = false;
        _error = err.toString();
        notifyListeners();
      },
    );
  }

  Future<void> markAllAsRead() async {
    _lastReadAt = DateTime.now().add(const Duration(seconds: 1));
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastReadKey, _lastReadAt.millisecondsSinceEpoch);
    } catch (_) {
      // Ignore storage errors if preferences are unavailable.
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
