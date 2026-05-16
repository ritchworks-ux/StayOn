import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'database_schema.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  static Database? _database;
  static String? debugDatabaseName;

  Future<void> initialize() async {
    if (kIsWeb) {
      debugPrint('StayOn: SQLite initialization skipped on web.');
      return;
    }
    await database;
  }

  Future<Database> get database async {
    if (kIsWeb) {
      throw UnsupportedError('SQLite is not supported on web in this build.');
    }
    final existing = _database;
    if (existing != null) {
      return existing;
    }

    final databasePath = await getDatabasesPath();
    final fullPath = path.join(
      databasePath,
      debugDatabaseName ?? DatabaseSchema.databaseName,
    );
    _database = await openDatabase(
      fullPath,
      version: DatabaseSchema.version,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE items ADD COLUMN price REAL',
          );
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE family_members ADD COLUMN email TEXT',
          );
          await db.execute(
            "ALTER TABLE family_members ADD COLUMN inviteStatus TEXT DEFAULT 'active'",
          );
        }
      },
      onOpen: (db) async {
        await _createSchema(db);
      },
    );
    return _database!;
  }

  Future<void> close() async {
    final db = _database;
    if (db == null) {
      return;
    }
    await db.close();
    _database = null;
  }

  static Future<void> _createSchema(Database db) async {
    for (final statement in DatabaseSchema.createStatements) {
      await db.execute(statement);
    }
    for (final statement in DatabaseSchema.indexStatements) {
      await db.execute(statement);
    }
  }
}
