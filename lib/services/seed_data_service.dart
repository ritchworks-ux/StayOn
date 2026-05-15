import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/stayon_item.dart';
import '../repositories/category_repository.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../utils/item_status.dart';

class SeedDataService {
  SeedDataService({
    AppDatabase? database,
    CategoryRepository? categoryRepository,
    FamilyRepository? familyRepository,
    ItemRepository? itemRepository,
  }) : _database = database ?? AppDatabase.instance,
       _categoryRepository = categoryRepository ?? CategoryRepository(),
       _familyRepository = familyRepository ?? FamilyRepository(),
       _itemRepository = itemRepository ?? ItemRepository();

  final AppDatabase _database;
  final CategoryRepository _categoryRepository;
  final FamilyRepository _familyRepository;
  final ItemRepository _itemRepository;

  Future<void> initializeDefaults() async {
    await _categoryRepository.seedDefaultCategoriesIfNeeded();
    await _familyRepository.seedDefaultFamilyIfNeeded();
  }

  Future<void> seedDemoItemsIfNeeded() async {
    final db = await _database.database;
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM items'),
        ) ??
        0;
    if (count > 0) {
      return;
    }

    final now = DateTime.now();
    final demoItems = [
      _demoItem(
        now: now,
        id: 'demo-health-insurance',
        name: 'Health Insurance',
        categoryId: 'insurance',
        type: 'renewal',
        daysFromNow: 12,
      ),
      _demoItem(
        now: now,
        id: 'demo-paracetamol',
        name: 'Paracetamol',
        categoryId: 'medicine',
        type: 'expiry',
        daysFromNow: 3,
      ),
      _demoItem(
        now: now,
        id: 'demo-almonds',
        name: 'Almonds',
        categoryId: 'grocery',
        type: 'expiry',
        daysFromNow: 6,
      ),
      _demoItem(
        now: now,
        id: 'demo-passport',
        name: 'Passport',
        categoryId: 'document',
        type: 'expiry',
        daysFromNow: 90,
      ),
      _demoItem(
        now: now,
        id: 'demo-premium-subscription',
        name: 'Premium Subscription',
        categoryId: 'subscription',
        type: 'renewal',
        daysFromNow: 30,
      ),
      _demoItem(
        now: now,
        id: 'demo-laptop-warranty',
        name: 'Laptop Warranty',
        categoryId: 'warranty',
        type: 'expiry',
        daysFromNow: 180,
      ),
    ];

    for (final item in demoItems) {
      await _itemRepository.createItem(item);
    }
  }

  StayOnItem _demoItem({
    required DateTime now,
    required String id,
    required String name,
    required String categoryId,
    required String type,
    required int daysFromNow,
  }) {
    final date = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(Duration(days: daysFromNow));
    final item = StayOnItem(
      id: id,
      name: name,
      categoryId: categoryId,
      assignedPersonId: 'you',
      type: type,
      date: date,
      reminderOffsets: const [7],
      status: itemStatusActive,
      isRecurring: false,
      createdAt: now,
      updatedAt: now,
    );
    return item.copyWith(status: calculateItemStatus(item));
  }
}
