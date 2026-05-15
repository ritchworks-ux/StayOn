import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/attachment.dart';

class AttachmentRepository {
  AttachmentRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Database> get _db => _database.database;

  Future<void> createAttachment(Attachment attachment) async {
    await (await _db).insert(
      'attachments',
      attachment.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Attachment>> getAttachmentsForItem(String itemId) async {
    final rows = await (await _db).query(
      'attachments',
      where: 'itemId = ?',
      whereArgs: [itemId],
      orderBy: 'createdAt DESC',
    );
    return rows.map(Attachment.fromMap).toList();
  }

  Future<void> deleteAttachment(String id) async {
    await (await _db).delete('attachments', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAttachmentsForItem(String itemId) async {
    await (await _db).delete(
      'attachments',
      where: 'itemId = ?',
      whereArgs: [itemId],
    );
  }
}
