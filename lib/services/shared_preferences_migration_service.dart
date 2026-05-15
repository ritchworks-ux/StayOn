import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/family_member.dart';
import '../models/stayon_item.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';

class SharedPreferencesMigrationService {
  SharedPreferencesMigrationService({
    ItemRepository? itemRepository,
    FamilyRepository? familyRepository,
  }) : _itemRepository = itemRepository ?? ItemRepository(),
       _familyRepository = familyRepository ?? FamilyRepository();

  static const String _migrationKey = 'stayon_sqlite_migration_completed_v1';
  static const String _itemsKey = 'stayon_items';
  static const String _familyKey = 'stayon_family_members';

  final ItemRepository _itemRepository;
  final FamilyRepository _familyRepository;

  Future<void> migrateIfNeeded() async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool(_migrationKey) == true) {
      return;
    }

    await _migrateItems(preferences);
    await _migrateFamily(preferences);
    await preferences.setBool(_migrationKey, true);
  }

  Future<void> _migrateItems(SharedPreferences preferences) async {
    final savedItems = preferences.getString(_itemsKey);
    if (savedItems == null || savedItems.trim().isEmpty) {
      return;
    }

    final decoded = jsonDecode(savedItems);
    if (decoded is! List) {
      return;
    }

    for (final value in decoded) {
      if (value is Map<String, Object?>) {
        await _itemRepository.createItem(StayOnItem.fromJson(value));
      } else if (value is Map) {
        await _itemRepository.createItem(
          StayOnItem.fromJson(Map<String, Object?>.from(value)),
        );
      }
    }
  }

  Future<void> _migrateFamily(SharedPreferences preferences) async {
    final savedFamily = preferences.getString(_familyKey);
    if (savedFamily == null || savedFamily.trim().isEmpty) {
      return;
    }

    final decoded = jsonDecode(savedFamily);
    if (decoded is! List) {
      return;
    }

    for (final value in decoded) {
      if (value is Map<String, Object?>) {
        await _familyRepository.createFamilyMember(
          FamilyMember.fromJson(value),
        );
      } else if (value is Map) {
        await _familyRepository.createFamilyMember(
          FamilyMember.fromJson(Map<String, Object?>.from(value)),
        );
      }
    }
  }
}
