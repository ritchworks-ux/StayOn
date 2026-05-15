import 'dart:convert';

import '../db/app_database.dart';
import '../models/attachment.dart';
import '../models/category_template.dart';
import '../models/family_member.dart';
import '../models/reminder.dart';
import '../models/stayon_item.dart';
import '../repositories/attachment_repository.dart';
import '../repositories/category_repository.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../repositories/reminder_repository.dart';

class BackupRestoreService {
  BackupRestoreService({
    AppDatabase? database,
    ItemRepository? itemRepository,
    CategoryRepository? categoryRepository,
    FamilyRepository? familyRepository,
    AttachmentRepository? attachmentRepository,
    ReminderRepository? reminderRepository,
  }) : _database = database ?? AppDatabase.instance,
       _itemRepository = itemRepository ?? ItemRepository(),
       _categoryRepository = categoryRepository ?? CategoryRepository(),
       _familyRepository = familyRepository ?? FamilyRepository(),
       _attachmentRepository = attachmentRepository ?? AttachmentRepository(),
       _reminderRepository = reminderRepository ?? ReminderRepository();

  final AppDatabase _database;
  final ItemRepository _itemRepository;
  final CategoryRepository _categoryRepository;
  final FamilyRepository _familyRepository;
  final AttachmentRepository _attachmentRepository;
  final ReminderRepository _reminderRepository;

  Future<Map<String, Object?>> exportBackupData() async {
    final db = await _database.database;
    return {
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'items': (await _itemRepository.getAllItems())
          .map((item) => item.toJson())
          .toList(),
      'categories': (await _categoryRepository.getCategories())
          .map((category) => category.toJson())
          .toList(),
      'familyMembers': (await _familyRepository.getFamilyMembers())
          .map((member) => member.toJson())
          .toList(),
      'attachments': (await db.query('attachments'))
          .map(Attachment.fromMap)
          .map((attachment) => attachment.toJson())
          .toList(),
      'reminders': (await _reminderRepository.getReminders())
          .map((reminder) => reminder.toJson())
          .toList(),
    };
  }

  bool validateBackupJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) {
        return false;
      }
      final backup = Map<String, Object?>.from(decoded);
      return backup['version'] is int &&
          backup['exportedAt'] is String &&
          backup['items'] is List &&
          backup['categories'] is List &&
          backup['familyMembers'] is List &&
          backup['attachments'] is List &&
          backup['reminders'] is List;
    } catch (_) {
      return false;
    }
  }

  Future<void> importBackupMerge(String rawJson) async {
    final backup = _decodeValidatedBackup(rawJson);
    await _upsertBackup(backup);
  }

  Future<void> importBackupReplace(String rawJson) async {
    final backup = _decodeValidatedBackup(rawJson);
    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.delete('reminders');
      await txn.delete('attachments');
      await txn.delete('items');
      await txn.delete('family_members');
      await txn.delete('categories');
    });
    await _upsertBackup(backup);
  }

  Map<String, Object?> _decodeValidatedBackup(String rawJson) {
    if (!validateBackupJson(rawJson)) {
      throw const FormatException('Invalid StayOn backup JSON.');
    }
    return Map<String, Object?>.from(jsonDecode(rawJson) as Map);
  }

  Future<void> _upsertBackup(Map<String, Object?> backup) async {
    for (final value in backup['categories'] as List) {
      await _categoryRepository.createCategory(
        CategoryTemplate.fromJson(Map<String, Object?>.from(value as Map)),
      );
    }
    for (final value in backup['familyMembers'] as List) {
      await _familyRepository.createFamilyMember(
        FamilyMember.fromJson(Map<String, Object?>.from(value as Map)),
      );
    }
    for (final value in backup['items'] as List) {
      await _itemRepository.createItem(
        StayOnItem.fromJson(Map<String, Object?>.from(value as Map)),
      );
    }
    for (final value in backup['attachments'] as List) {
      await _attachmentRepository.createAttachment(
        Attachment.fromJson(Map<String, Object?>.from(value as Map)),
      );
    }
    for (final value in backup['reminders'] as List) {
      await _reminderRepository.createReminder(
        Reminder.fromJson(Map<String, Object?>.from(value as Map)),
      );
    }
  }
}
