import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:stayon/db/app_database.dart';
import 'package:stayon/db/database_schema.dart';
import 'package:stayon/main.dart';
import 'package:stayon/repositories/category_repository.dart';
import 'package:stayon/repositories/family_repository.dart';
import 'package:stayon/services/seed_data_service.dart';
import 'package:stayon/screens/add_item_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    AppDatabase.debugDatabaseName = 'stayon_widget_test.db';
  });

  setUp(() async {
    await AppDatabase.instance.close();
    final dbPath = path.join(
      await getDatabasesPath(),
      AppDatabase.debugDatabaseName ?? DatabaseSchema.databaseName,
    );
    await deleteDatabase(dbPath);
    await AppDatabase.instance.initialize();
    await CategoryRepository().seedDefaultCategoriesIfNeeded();
    await FamilyRepository().seedDefaultFamilyIfNeeded();
    await SeedDataService().seedDemoItemsIfNeeded();
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  testWidgets('StayOn opens on the home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const StayOnApp());
    await tester.pumpAndSettle();

    expect(find.text('StayOn'), findsOneWidget);
    expect(
      find.text('Your everyday expiry and renewal companion.'),
      findsWidgets,
    );
    expect(find.text('Due Soon'), findsOneWidget);
    expect(find.text('+ Add Item'), findsOneWidget);
  });

  testWidgets('AddItemScreen shows manual form and attachments', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const StayOnAppShell(child: AddItemScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Item Name'), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Important Date'), findsOneWidget);
    expect(find.text('Reminder'), findsOneWidget);
    expect(find.text('Assigned To'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Smart Attachments'), findsOneWidget);
    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Upload Photo'), findsOneWidget);
    expect(find.text('Upload File'), findsOneWidget);
  });
}

class StayOnAppShell extends StatelessWidget {
  const StayOnAppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: child);
  }
}
