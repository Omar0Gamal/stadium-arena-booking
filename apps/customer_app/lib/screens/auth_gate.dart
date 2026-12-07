import 'package:arena_core/arena_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/auth_controller.dart';
import 'customer_home_screen.dart';
import 'login_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authRepo = context.read<AuthRepository>();

    return StreamBuilder<User?>(
      stream: authRepo.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.data == null) {
          return const LoginScreen();
        }

        return const _CustomerSessionShell();
      },
    );
  }
}

class _CustomerSessionShell extends StatefulWidget {
  const _CustomerSessionShell();

  @override
  State<_CustomerSessionShell> createState() => _CustomerSessionShellState();
}

class _CustomerSessionShellState extends State<_CustomerSessionShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthController>().loadCurrentUser();
    });
  }

  @override
  Widget build(BuildContext context) {
    return const CustomerHomeScreen();
  }
}
