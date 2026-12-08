import 'package:arena_core/arena_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'cubits/vendor_notifications_cubit.dart';
import 'cubits/vendor_shows_cubit.dart';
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
  final notificationService = VendorNotificationService();
  await notificationService.initialize();

  runApp(
    VendorApp(
      showRepository: showRepository,
      bookingRepository: bookingRepository,
      notificationService: notificationService,
    ),
  );
}

class VendorApp extends StatelessWidget {
  const VendorApp({
    super.key,
    required this.showRepository,
    required this.bookingRepository,
    required this.notificationService,
  });

  final ShowRepository showRepository;
  final BookingRepository bookingRepository;
  final VendorNotificationService notificationService;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ShowRepository>.value(value: showRepository),
        RepositoryProvider<BookingRepository>.value(value: bookingRepository),
        RepositoryProvider<VendorNotificationService>.value(
          value: notificationService,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<VendorShowsCubit>(
            create: (_) => VendorShowsCubit(showRepository: showRepository),
          ),
          BlocProvider<VendorNotificationsCubit>(
            create: (_) => VendorNotificationsCubit(
              bookingRepository: bookingRepository,
              notificationService: notificationService,
            )..start(),
          ),
        ],
        child: MaterialApp(
          title: 'Arena Vendor',
          debugShowCheckedModeBanner: false,
          theme: ArenaTheme.vendorTheme(),
          home: const VendorHomeScreen(),
        ),
      ),
    );
  }
}
