import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:stayon/db/app_database.dart';
import 'package:stayon/db/database_schema.dart';
import 'package:stayon/models/family_member.dart';
import 'package:stayon/models/stayon_item.dart';
import 'package:stayon/repositories/category_repository.dart';
import 'package:stayon/repositories/family_repository.dart';
import 'package:stayon/repositories/item_repository.dart';
import 'package:stayon/utils/item_status.dart';

void main() {
  late ItemRepository itemRepository;
  late FamilyRepository familyRepository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    AppDatabase.debugDatabaseName = 'stayon_repository_test.db';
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
    itemRepository = ItemRepository();
    familyRepository = FamilyRepository();
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  test('creates and updates an item through SQLite repository', () async {
    final now = DateTime(2026, 5, 14);
    final item = StayOnItem(
      id: 'repo-item',
      name: 'Repository Item',
      categoryId: 'medicine',
      type: 'expiry',
      date: now.add(const Duration(days: 12)),
      reminderOffsets: const [7],
      status: itemStatusActive,
      isRecurring: false,
      createdAt: now,
      updatedAt: now,
    );

    await itemRepository.createItem(item);
    final created = await itemRepository.getItemById(item.id);
    expect(created?.name, 'Repository Item');
    expect(created?.status, itemStatusDueSoon);

    await itemRepository.updateItem(
      created!.copyWith(
        name: 'Updated Repository Item',
        date: now.add(const Duration(days: 45)),
      ),
    );
    final updated = await itemRepository.getItemById(item.id);
    expect(updated?.name, 'Updated Repository Item');
    expect(updated?.status, itemStatusUpcoming);
  });

  test(
    'creates, updates, and deletes a family member through repository',
    () async {
      final now = DateTime(2026, 5, 14);
      final member = FamilyMember(
        id: 'repo-person',
        name: 'Repo Person',
        role: 'viewer',
        avatarColor: '#6DBF7B',
        createdAt: now,
      );

      await familyRepository.createFamilyMember(member);
      expect(
        (await familyRepository.getFamilyMembers()).map((member) => member.id),
        contains('repo-person'),
      );

      await familyRepository.updateFamilyMember(
        member.copyWith(name: 'Repo Editor', role: 'editor'),
      );
      final updated = (await familyRepository.getFamilyMembers()).firstWhere(
        (member) => member.id == 'repo-person',
      );
      expect(updated.name, 'Repo Editor');
      expect(updated.role, 'editor');

      await familyRepository.deleteFamilyMember('repo-person');
      expect(
        (await familyRepository.getFamilyMembers()).map((member) => member.id),
        isNot(contains('repo-person')),
      );
    },
  );
}
