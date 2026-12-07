import 'package:arena_core/arena_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'controllers/vendor_notifications_controller.dart';
import 'firebase_options.dart';
import 'screens/vendor_home_screen.dart';
import 'services/vendor_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final showRepository = ShowRepository();
  final bookingRepository = BookingRepository();
  final notificationService = VendorNotificationService(
    bookingRepository: bookingRepository,
  );
  await notificationService.initialize();

  final notificationsController = VendorNotificationsController(
    bookingRepository: bookingRepository,
  );
  await notificationsController.start();

  runApp(
    VendorApp(
      showRepository: showRepository,
      bookingRepository: bookingRepository,
      notificationService: notificationService,
      notificationsController: notificationsController,
    ),
  );
}

class VendorApp extends StatelessWidget {
  const VendorApp({
    super.key,
    required this.showRepository,
    required this.bookingRepository,
    required this.notificationService,
    required this.notificationsController,
  });

  final ShowRepository showRepository;
  final BookingRepository bookingRepository;
  final VendorNotificationService notificationService;
  final VendorNotificationsController notificationsController;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ShowRepository>.value(value: showRepository),
        Provider<BookingRepository>.value(value: bookingRepository),
        Provider<VendorNotificationService>.value(value: notificationService),
        ChangeNotifierProvider<VendorNotificationsController>.value(
          value: notificationsController,
        ),
      ],
      child: MaterialApp(
        title: 'Arena Vendor',
        debugShowCheckedModeBanner: false,
        theme: ArenaTheme.vendorTheme(),
        home: const VendorHomeScreen(),
      ),
    );
  }
}
