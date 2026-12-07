import 'package:arena_core/arena_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'controllers/auth_controller.dart';
import 'firebase_options.dart';
import 'screens/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final authRepository = AuthRepository();
  final showRepository = ShowRepository();
  final bookingRepository = BookingRepository();

  runApp(
    CustomerApp(
      authRepository: authRepository,
      showRepository: showRepository,
      bookingRepository: bookingRepository,
    ),
  );
}

class CustomerApp extends StatelessWidget {
  const CustomerApp({
    super.key,
    required this.authRepository,
    required this.showRepository,
    required this.bookingRepository,
    this.homeOverride,
  });

  final AuthRepository authRepository;
  final ShowRepository showRepository;
  final BookingRepository bookingRepository;
  final Widget? homeOverride;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepository),
        Provider<ShowRepository>.value(value: showRepository),
        Provider<BookingRepository>.value(value: bookingRepository),
        ChangeNotifierProvider<AuthController>(
          create: (_) => AuthController(authRepository: authRepository),
        ),
      ],
      child: MaterialApp(
        title: 'Arena Tickets',
        debugShowCheckedModeBanner: false,
        theme: ArenaTheme.customerTheme(),
        home: homeOverride ?? const AuthGate(),
      ),
    );
  }
}
