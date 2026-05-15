import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/stayon_item.dart';
import '../utils/item_status.dart';

class ItemRepository {
  ItemRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Database> get _db => _database.database;

  Future<void> createItem(StayOnItem item) async {
    final savedItem = item.copyWith(
      status: calculateItemStatus(item),
      updatedAt: DateTime.now(),
    );
    await (await _db).insert(
      'items',
      savedItem.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateItem(StayOnItem item) async {
    final savedItem = item.copyWith(
      status: calculateItemStatus(item),
      updatedAt: DateTime.now(),
    );
    await (await _db).update(
      'items',
      savedItem.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> deleteItem(String id) async {
    await (await _db).delete('items', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> archiveItem(String id) async {
    final item = await getItemById(id);
    if (item == null) {
      return;
    }
    final now = DateTime.now();
    await updateItem(
      item.copyWith(
        archivedAt: now,
        status: itemStatusArchived,
        updatedAt: now,
      ),
    );
  }

  Future<StayOnItem?> getItemById(String id) async {
    final rows = await (await _db).query(
      'items',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return _withFreshStatus(StayOnItem.fromMap(rows.first));
  }

  Future<List<StayOnItem>> getAllItems() async {
    return _query(orderBy: 'date ASC');
  }

  Future<List<StayOnItem>> getActiveItems() async {
    final items = await getAllItems();
    return items.where((item) => item.archivedAt == null).toList();
  }

  Future<List<StayOnItem>> getArchivedItems() async {
    final items = await getAllItems();
    return items.where((item) => item.archivedAt != null).toList();
  }

  Future<List<StayOnItem>> getItemsByStatus(String status) async {
    final items = await getAllItems();
    return items.where((item) => calculateItemStatus(item) == status).toList();
  }

  Future<List<StayOnItem>> getItemsByCategory(String categoryId) async {
    return _query(
      where: 'categoryId = ?',
      whereArgs: [categoryId],
      orderBy: 'date ASC',
    );
  }

  Future<List<StayOnItem>> getItemsByPerson(String personId) async {
    return _query(
      where: 'assignedPersonId = ?',
      whereArgs: [personId],
      orderBy: 'date ASC',
    );
  }

  Future<List<StayOnItem>> searchItems(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return getAllItems();
    }
    return _query(
      where: 'name LIKE ? OR notes LIKE ?',
      whereArgs: ['%$trimmed%', '%$trimmed%'],
      orderBy: 'date ASC',
    );
  }

  Future<void> markRenewed(String id, DateTime newDate) async {
    final item = await getItemById(id);
    if (item == null) {
      return;
    }
    await updateItem(
      item.copyWith(
        date: newDate,
        expiryDate: newDate,
        renewedAt: DateTime.now(),
        archivedAt: null,
      ),
    );
  }

  Future<void> markDone(String id) async {
    final item = await getItemById(id);
    if (item == null) {
      return;
    }
    final now = DateTime.now();
    await updateItem(
      item.copyWith(
        isDone: true,
        completedAt: now,
        archivedAt: now,
        status: itemStatusArchived,
      ),
    );
  }

  Future<List<StayOnItem>> _query({
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
  }) async {
    final rows = await (await _db).query(
      'items',
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
    );
    return rows.map(StayOnItem.fromMap).map(_withFreshStatus).toList();
  }

  StayOnItem _withFreshStatus(StayOnItem item) {
    return item.copyWith(status: calculateItemStatus(item));
  }
}
