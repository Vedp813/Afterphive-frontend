import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'provider/app_provider.dart';
import 'screens/auth_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'service/firebase_auth_service.dart';
import 'service/notification_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Non-blocking background Firebase warm-up so frame 1 paints in < 100ms!
  unawaited(FirebaseAuthService.ensureFirebaseReady());
  runApp(const AfterPhiveApp());
}

class AfterPhiveApp extends StatelessWidget {
  const AfterPhiveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider()..initialize(),
      child: Consumer<AppProvider>(
        builder: (context, provider, _) {
          return MaterialApp(
            title: 'AfterPhive',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: NotificationService.messengerKey,
            themeMode: provider.themeMode,
            theme: AppTheme.consumerLightTheme,
            darkTheme: AppTheme.consumerDarkTheme,
            home: const _RootGate(),
          );
        },
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final palette = AppPalette.of(context);

    if (provider.initializing) {
      // Matches native launch_background (#FAF9F6 light / #0F1115 dark) with branded coral mark — zero blank white spinner!
      return Scaffold(
        backgroundColor: palette.canvas,
        body: Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.brand,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.sports_tennis_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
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
