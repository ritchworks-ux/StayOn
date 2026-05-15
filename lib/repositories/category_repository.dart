import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/category_template.dart';

class CategoryRepository {
  CategoryRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Database> get _db => _database.database;

  Future<List<CategoryTemplate>> getCategories() async {
    final rows = await (await _db).query(
      'categories',
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(CategoryTemplate.fromMap).toList();
  }

  Future<void> createCategory(CategoryTemplate category) async {
    await (await _db).insert(
      'categories',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateCategory(CategoryTemplate category) async {
    await (await _db).update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<void> deleteCategory(String id) async {
    await (await _db).delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> seedDefaultCategoriesIfNeeded() async {
    final count =
        Sqflite.firstIntValue(
          await (await _db).rawQuery('SELECT COUNT(*) FROM categories'),
        ) ??
        0;
    if (count > 0) {
      return;
    }
    final batch = (await _db).batch();
    for (final category in CategoryTemplates.all) {
      batch.insert('categories', category.toMap());
    }
    await batch.commit(noResult: true);
  }
}
