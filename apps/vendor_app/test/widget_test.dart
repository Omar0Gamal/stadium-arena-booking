import 'package:arena_core/arena_core.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/controllers/add_show_controller.dart';
import 'package:vendor_app/controllers/vendor_notifications_controller.dart';
import 'package:vendor_app/main.dart';
import 'package:vendor_app/services/vendor_notification_service.dart';

void main() {
  testWidgets(
      'VendorApp opens directly to dashboard without authentication and lists shows',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final firestore = FakeFirebaseFirestore();
    final showRepo = ShowRepository(firestore: firestore);
    final bookingRepo = BookingRepository(firestore: firestore);

    await showRepo.createShow(
      title: 'Nitro Stunt Arena',
      description: 'Live freestyle motocross stunt show',
      imageBase64: 'dGVzdA==',
      showDate: DateTime(2026, 12, 20),
      slots: const [
        TimeSlotInput(label: '2:00 PM Afternoon Session', time24h: '14:00'),
        TimeSlotInput(label: '7:00 PM Main Event', time24h: '19:00'),
      ],
    );

    final notificationService = VendorNotificationService(
      bookingRepository: bookingRepo,
    );
    final notificationsController = VendorNotificationsController(
      bookingRepository: bookingRepo,
    );
    await notificationsController.start();

    await tester.pumpWidget(
      VendorApp(
        showRepository: showRepo,
        bookingRepository: bookingRepo,
        notificationService: notificationService,
        notificationsController: notificationsController,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Arena Vendor'), findsOneWidget);
    expect(find.text('Nitro Stunt Arena'), findsOneWidget);
    expect(find.text('Add Show'), findsOneWidget);

    await notificationService.dispose();
    notificationsController.dispose();
  });

  test('AddShowController enforces max 5 daily time slots and rejects duplicates',
      () {
    final firestore = FakeFirebaseFirestore();
    final controller = AddShowController(
      showRepository: ShowRepository(firestore: firestore),
    );

    expect(
      controller.addSlot(const TimeSlotInput(label: '10:00 AM', time24h: '10:00')),
      isNull,
    );
    // Duplicate time rejected
    expect(
      controller.addSlot(const TimeSlotInput(label: '10:00 AM Dup', time24h: '10:00')),
      isNotNull,
    );

    for (final t in ['12:00', '14:00', '16:00', '19:00']) {
      expect(
        controller.addSlot(TimeSlotInput(label: 'Slot $t', time24h: t)),
        isNull,
      );
    }

    expect(controller.slots.length, equals(5));
    expect(controller.canAddMoreSlots, isFalse);

    // 6th slot rejected
    expect(
      controller.addSlot(const TimeSlotInput(label: '21:00', time24h: '21:00')),
      isNotNull,
    );
    controller.dispose();
  });
}
