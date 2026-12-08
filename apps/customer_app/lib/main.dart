import 'package:arena_core/arena_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'cubits/auth_cubit.dart';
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
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<ShowRepository>.value(value: showRepository),
        RepositoryProvider<BookingRepository>.value(value: bookingRepository),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthCubit>(
            create: (_) => AuthCubit(authRepository: authRepository),
          ),
        ],
        child: MaterialApp(
          title: 'Arena Tickets',
          debugShowCheckedModeBanner: false,
          theme: ArenaTheme.customerTheme(),
          home: homeOverride ?? const AuthGate(),
        ),
      ),
    );
  }
}
