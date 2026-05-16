import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'db/app_database.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/notification_service.dart';
import 'services/plan_service.dart';
import 'services/seed_data_service.dart';
import 'services/shared_preferences_migration_service.dart';
import 'services/theme_service.dart';
import 'theme/stayon_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initializeAppFoundation();
  final prefs = await SharedPreferences.getInstance();
  final seenOnboarding = prefs.getBool('seen_onboarding_v1') ?? false;
  runApp(StayOnApp(showOnboarding: !seenOnboarding));
}

Future<void> _initializeAppFoundation() async {
  await NotificationService.initialize();
  await ThemeService.instance.loadSaved();
  await PlanService.instance.loadSaved();
  if (kIsWeb) return;
  try {
    await AppDatabase.instance.initialize();
    final seedDataService = SeedDataService();
    await seedDataService.initializeDefaults();
    await SharedPreferencesMigrationService().migrateIfNeeded();
    await seedDataService.seedDemoItemsIfNeeded();
  } catch (error) {
    debugPrint('StayOn: Local data foundation initialization failed. $error');
  }
}

class StayOnApp extends StatelessWidget {
  const StayOnApp({super.key, required this.showOnboarding});

  final bool showOnboarding;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeService.instance.themeMode,
      builder: (_, mode, _) => MaterialApp(
        title: 'StayOn',
        debugShowCheckedModeBanner: false,
        theme: StayOnTheme.lightTheme,
        darkTheme: StayOnTheme.darkTheme,
        themeMode: mode,
        home: showOnboarding ? const OnboardingScreen() : const HomeScreen(),
      ),
    );
  }
}
