import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/family_member.dart';

class FamilyRepository {
  FamilyRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Database> get _db => _database.database;

  Future<List<FamilyMember>> getFamilyMembers() async {
    final rows = await (await _db).query(
      'family_members',
      orderBy: 'createdAt ASC',
    );
    return rows.map(FamilyMember.fromMap).toList();
  }

  Future<void> createFamilyMember(FamilyMember member) async {
    await (await _db).insert(
      'family_members',
      member.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateFamilyMember(FamilyMember member) async {
    await (await _db).update(
      'family_members',
      member.toMap(),
      where: 'id = ?',
      whereArgs: [member.id],
    );
  }

  Future<void> deleteFamilyMember(String id) async {
    await (await _db).delete(
      'family_members',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> seedDefaultFamilyIfNeeded() async {
    final count =
        Sqflite.firstIntValue(
          await (await _db).rawQuery('SELECT COUNT(*) FROM family_members'),
        ) ??
        0;
    if (count > 0) {
      return;
    }

    final now = DateTime.now();
    final members = [
      FamilyMember(
        id: 'you',
        name: 'You',
        role: 'owner',
        avatarColor: '#6DBF7B',
        createdAt: now,
      ),
      FamilyMember(
        id: 'meera',
        name: 'Meera',
        role: 'viewer',
        avatarColor: '#FFD166',
        createdAt: now,
      ),
      FamilyMember(
        id: 'rohan',
        name: 'Rohan',
        role: 'editor',
        avatarColor: '#7CC6F2',
        createdAt: now,
      ),
      FamilyMember(
        id: 'aisha',
        name: 'Aisha',
        role: 'viewer',
        avatarColor: '#FF8A7A',
        createdAt: now,
      ),
    ];

    final batch = (await _db).batch();
    for (final member in members) {
      batch.insert('family_members', member.toMap());
    }
    await batch.commit(noResult: true);
  }
}
