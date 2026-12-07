import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class VendorNotificationService {
  VendorNotificationService({
    required BookingRepository bookingRepository,
    FlutterLocalNotificationsPlugin? plugin,
  })  : _bookingRepository = bookingRepository,
        _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String _channelId = 'arena_bookings_channel';
  static const String _channelName = 'Seat Bookings';
  static const String _channelDescription =
      'Alerts when customers book seats for your shows.';

  final BookingRepository _bookingRepository;
  final FlutterLocalNotificationsPlugin _plugin;

  final StreamController<BookingEvent> _incomingController =
      StreamController<BookingEvent>.broadcast();
  final StreamController<({String showId, String slotId})> _tapController =
      StreamController<({String showId, String slotId})>.broadcast();

  StreamSubscription<BookingEvent>? _eventsSub;
  bool _initialized = false;
  int _nextNotificationId = 1000;

  Stream<BookingEvent> get onBookingNotification => _incomingController.stream;

  Stream<({String showId, String slotId})> get onNotificationTap =>
      _tapController.stream;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    try {
      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.max,
        ),
      );
      await androidImpl?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Notification setup warning: $e');
    }

    _eventsSub = _bookingRepository.watchIncomingBookingEvents().listen(
      (event) async {
        _incomingController.add(event);
        await _showOsNotification(event);
      },
      onError: (Object error) {
        debugPrint('Booking listener error: $error');
      },
    );
  }

  Future<void> _showOsNotification(BookingEvent event) async {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(''),
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );

    try {
      await _plugin.show(
        _nextNotificationId++,
        event.notificationTitle,
        event.notificationBody,
        details,
        payload: '${event.showId}|${event.slotId}',
      );
    } catch (e) {
      debugPrint('Could not show notification: $e');
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || !payload.contains('|')) return;
    final parts = payload.split('|');
    if (parts.length == 2) {
      _tapController.add((showId: parts[0], slotId: parts[1]));
    }
  }

  Future<void> dispose() async {
    await _eventsSub?.cancel();
    await _incomingController.close();
    await _tapController.close();
  }
}
