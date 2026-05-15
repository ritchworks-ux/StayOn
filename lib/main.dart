import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'db/app_database.dart';
import 'services/seed_data_service.dart';
import 'services/shared_preferences_migration_service.dart';
import 'services/notification_service.dart';
import 'screens/home_screen.dart';
import 'theme/stayon_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initializeAppFoundation();
  runApp(const StayOnApp());
}

Future<void> _initializeAppFoundation() async {
  await NotificationService.initialize();

  if (kIsWeb) {
    return;
  }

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
  const StayOnApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StayOn',
      debugShowCheckedModeBanner: false,
      theme: StayOnTheme.lightTheme,
      home: const HomeScreen(),
    );
  }
}
