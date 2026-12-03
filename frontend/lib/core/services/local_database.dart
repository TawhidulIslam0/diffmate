import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/comparison_record.dart';
import 'cloud_sync_store.dart';

class LocalDatabase implements CloudSyncStore {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final path = join(await getDatabasesPath(), 'diffmate.sqlite');
    _database = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE comparisons ('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'client_id TEXT NOT NULL, '
          'cloud_user_id TEXT, '
          'is_deleted INTEGER NOT NULL DEFAULT 0, '
          'title TEXT NOT NULL, '
          'original_text TEXT NOT NULL, '
          'revised_text TEXT NOT NULL, '
          'created_at TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE INDEX comparisons_client_cloud_idx '
          'ON comparisons(client_id, cloud_user_id)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE comparisons ADD COLUMN client_id TEXT');
          await db.execute(
            'ALTER TABLE comparisons ADD COLUMN cloud_user_id TEXT',
          );
          await db.execute(
            'ALTER TABLE comparisons ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
          );
          final rows = await db.query('comparisons', columns: ['id']);
          for (final row in rows) {
            await db.update(
              'comparisons',
              {'client_id': ComparisonRecord.createClientId()},
              where: 'id = ?',
              whereArgs: [row['id']],
            );
          }
          await db.execute(
            'CREATE INDEX comparisons_client_cloud_idx '
            'ON comparisons(client_id, cloud_user_id)',
          );
        }
      },
    );
    return _database!;
  }

  Future<int> save(ComparisonRecord record) async {
    final db = await database;
    return db.insert('comparisons', {
      'client_id': record.clientId,
      'cloud_user_id': record.cloudUserId,
      'is_deleted': record.isDeleted ? 1 : 0,
      'title': record.title,
      'original_text': record.originalText,
      'revised_text': record.revisedText,
      'created_at': record.createdAt.toIso8601String(),
    });
  }

  Future<List<ComparisonRecord>> all() async {
    final db = await database;
    final rows = await db.query(
      'comparisons',
      where: 'is_deleted = 0',
      orderBy: 'created_at DESC',
    );
    return rows.map(_fromRow).toList();
  }

  Future<void> delete(int id) async {
    final db = await database;
    final rows = await db.query(
      'comparisons',
      columns: ['cloud_user_id'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;

    if (rows.single['cloud_user_id'] == null) {
      await db.delete('comparisons', where: 'id = ?', whereArgs: [id]);
    } else {
      await db.update(
        'comparisons',
        {'is_deleted': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
  }

  @override
  Future<List<ComparisonRecord>> allForSync(String userId) async {
    final db = await database;
    final rows = await db.query(
      'comparisons',
      where: 'cloud_user_id IS NULL OR cloud_user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(_fromRow).toList();
  }

  @override
  Future<void> markSynced(String clientId, String userId) async {
    final db = await database;
    await db.update(
      'comparisons',
      {'cloud_user_id': userId},
      where: 'client_id = ? AND (cloud_user_id IS NULL OR cloud_user_id = ?)',
      whereArgs: [clientId, userId],
    );
  }

  @override
  Future<void> markDeleted(String clientId, String userId) async {
    final db = await database;
    await db.update(
      'comparisons',
      {'cloud_user_id': userId, 'is_deleted': 1},
      where: 'client_id = ? AND (cloud_user_id IS NULL OR cloud_user_id = ?)',
      whereArgs: [clientId, userId],
    );
  }

  @override
  Future<void> removeByClientId(String clientId, String userId) async {
    final db = await database;
    await db.delete(
      'comparisons',
      where: 'client_id = ? AND (cloud_user_id IS NULL OR cloud_user_id = ?)',
      whereArgs: [clientId, userId],
    );
  }

  @override
  Future<void> saveCloudRecord(ComparisonRecord record, String userId) async {
    final db = await database;
    final values = {
      'client_id': record.clientId,
      'cloud_user_id': userId,
      'is_deleted': 0,
      'title': record.title,
      'original_text': record.originalText,
      'revised_text': record.revisedText,
      'created_at': record.createdAt.toIso8601String(),
    };
    final existing = await db.query(
      'comparisons',
      columns: ['id'],
      where: 'client_id = ? AND (cloud_user_id IS NULL OR cloud_user_id = ?)',
      whereArgs: [record.clientId, userId],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert('comparisons', values);
    } else {
      await db.update(
        'comparisons',
        values,
        where: 'id = ?',
        whereArgs: [existing.single['id']],
      );
    }
  }

  ComparisonRecord _fromRow(Map<String, Object?> row) => ComparisonRecord(
    id: row['id'] as int,
    clientId: row['client_id'] as String,
    cloudUserId: row['cloud_user_id'] as String?,
    isDeleted: row['is_deleted'] == 1,
    title: row['title'] as String,
    originalText: row['original_text'] as String,
    revisedText: row['revised_text'] as String,
    createdAt: DateTime.parse(row['created_at'] as String),
  );
}
