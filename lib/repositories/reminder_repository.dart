import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/reminder.dart';
import '../utils/item_status.dart';

class ReminderRepository {
  ReminderRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Database> get _db => _database.database;

  Future<void> createReminder(Reminder reminder) async {
    await (await _db).insert(
      'reminders',
      reminder.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateReminder(Reminder reminder) async {
    await (await _db).update(
      'reminders',
      reminder.toMap(),
      where: 'id = ?',
      whereArgs: [reminder.id],
    );
  }

  Future<List<Reminder>> getReminders() async {
    final rows = await (await _db).query(
      'reminders',
      orderBy: 'scheduledFor ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<List<Reminder>> getRemindersForItem(String itemId) async {
    final rows = await (await _db).query(
      'reminders',
      where: 'itemId = ?',
      whereArgs: [itemId],
      orderBy: 'scheduledFor ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<void> deleteReminder(String id) async {
    await (await _db).delete('reminders', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteRemindersForItem(String itemId) async {
    await (await _db).delete(
      'reminders',
      where: 'itemId = ?',
      whereArgs: [itemId],
    );
  }

  Future<List<Reminder>> getUpcomingReminders() async {
    final today = dateOnly(DateTime.now());
    final rows = await (await _db).query(
      'reminders',
      where: 'status = ? AND scheduledFor > ?',
      whereArgs: ['scheduled', today.toIso8601String()],
      orderBy: 'scheduledFor ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<List<Reminder>> getTodayReminders() async {
    final today = dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final rows = await (await _db).query(
      'reminders',
      where: 'status = ? AND scheduledFor >= ? AND scheduledFor < ?',
      whereArgs: [
        'scheduled',
        today.toIso8601String(),
        tomorrow.toIso8601String(),
      ],
      orderBy: 'scheduledFor ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<List<Reminder>> getMissedReminders() async {
    final today = dateOnly(DateTime.now());
    final rows = await (await _db).query(
      'reminders',
      where: 'status = ? AND scheduledFor < ?',
      whereArgs: ['scheduled', today.toIso8601String()],
      orderBy: 'scheduledFor ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }
}
