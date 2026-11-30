import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/comparison_record.dart';

class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final path = join(await getDatabasesPath(), 'diffmate.sqlite');
    _database = await openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('CREATE TABLE comparisons (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, original_text TEXT NOT NULL, revised_text TEXT NOT NULL, created_at TEXT NOT NULL)');
    });
    return _database!;
  }

  Future<int> save(ComparisonRecord record) async {
    final db = await database;
    return db.insert('comparisons', {
      'title': record.title, 'original_text': record.originalText,
      'revised_text': record.revisedText, 'created_at': record.createdAt.toIso8601String(),
    });
  }

  Future<List<ComparisonRecord>> all() async {
    final db = await database;
    final rows = await db.query('comparisons', orderBy: 'created_at DESC');
    return rows.map((row) => ComparisonRecord(
      id: row['id'] as int, title: row['title'] as String,
      originalText: row['original_text'] as String, revisedText: row['revised_text'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
    )).toList();
  }

  Future<void> delete(int id) async {
    final db = await database;
    await db.delete('comparisons', where: 'id = ?', whereArgs: [id]);
  }
}
