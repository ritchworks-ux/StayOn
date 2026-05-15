import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stayon/models/stayon_item.dart';
import 'package:stayon/services/backup_restore_service.dart';
import 'package:stayon/utils/item_status.dart';
import 'package:stayon/utils/reminder_utils.dart';

void main() {
  group('item status calculation', () {
    final today = DateTime(2026, 5, 14);

    test('returns archived when archivedAt exists', () {
      final item = _item(date: today, archivedAt: today);

      expect(calculateItemStatus(item, now: today), itemStatusArchived);
    });

    test('returns expired for past dates', () {
      final item = _item(date: today.subtract(const Duration(days: 1)));

      expect(calculateItemStatus(item, now: today), itemStatusExpired);
    });

    test('returns due soon for today and next 30 days', () {
      expect(
        calculateItemStatus(_item(date: today), now: today),
        itemStatusDueSoon,
      );
      expect(
        calculateItemStatus(
          _item(date: today.add(const Duration(days: 30))),
          now: today,
        ),
        itemStatusDueSoon,
      );
    });

    test('returns upcoming for dates beyond 30 days', () {
      final item = _item(date: today.add(const Duration(days: 31)));

      expect(calculateItemStatus(item, now: today), itemStatusUpcoming);
    });
  });

  group('reminder date calculation', () {
    test('schedules valid offsets and reports past reminders', () {
      final today = DateTime(2026, 5, 14);
      final item = _item(
        date: DateTime(2026, 5, 20),
        reminderOffsets: const [0, 7],
      );

      final result = reminderScheduleForItem(item, now: today);

      expect(result.scheduled.map((date) => date.label), ['On the day']);
      expect(result.skipped.single.offsetDays, 7);
    });
  });

  group('model serialization', () {
    test('StayOnItem round trips through map and json', () {
      final item = _item(date: DateTime(2026, 5, 20));

      expect(StayOnItem.fromMap(item.toMap()).id, item.id);
      expect(StayOnItem.fromJson(item.toJson()).name, item.name);
    });
  });

  group('backup validation', () {
    test('rejects invalid json and accepts backup shape', () {
      final service = BackupRestoreService();

      expect(service.validateBackupJson('{bad'), isFalse);
      expect(
        service.validateBackupJson(
          jsonEncode({
            'version': 1,
            'exportedAt': DateTime(2026, 5, 14).toIso8601String(),
            'items': [],
            'categories': [],
            'familyMembers': [],
            'attachments': [],
            'reminders': [],
          }),
        ),
        isTrue,
      );
    });
  });
}

StayOnItem _item({
  DateTime? date,
  List<int> reminderOffsets = const [7],
  DateTime? archivedAt,
}) {
  final now = DateTime(2026, 5, 14);
  return StayOnItem(
    id: 'item-1',
    name: 'Test item',
    categoryId: 'medicine',
    type: 'expiry',
    date: date ?? now,
    reminderOffsets: reminderOffsets,
    status: itemStatusActive,
    isRecurring: false,
    createdAt: now,
    updatedAt: now,
    archivedAt: archivedAt,
  );
}
