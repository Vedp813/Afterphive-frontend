import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'provider/app_provider.dart';
import 'screens/auth_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'service/firebase_auth_service.dart';
import 'service/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Safe non-throwing initialization: works immediately when google-services.json / GoogleService-Info.plist is added
  await FirebaseAuthService.ensureFirebaseReady();
  runApp(const AfterPhiveApp());
}

class AfterPhiveApp extends StatelessWidget {
  const AfterPhiveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider()..initialize(),
      child: MaterialApp(
        title: 'AfterPhive',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: NotificationService.messengerKey,
        theme: AppTheme.darkTheme,
        home: const _RootGate(),
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    if (provider.initializing) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.brand),
        ),
      );
    }

    if (!provider.isAuthenticated) {
      return const AuthScreen();
    }

    if (provider.needsOnboarding) {
      return const OnboardingScreen();
    }

    return const MainShell();
  }
}
