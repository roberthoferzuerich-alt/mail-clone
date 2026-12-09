import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/email_model.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;
  static bool _isSupported = !kIsWeb;

  Future<Database?> get database async {
    if (!_isSupported) return null;
    if (_database != null) return _database;
    try {
      _database = await _initDatabase();
      return _database;
    } catch (_) {
      // Gracefully disable local SQLite cache on platforms without FFI setup.
      _isSupported = false;
      return null;
    }
  }

  Future<Database> _initDatabase() async {
    final path = join(await getDatabasesPath(), 'mail_clone.db');
    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE emails(
        id INTEGER PRIMARY KEY,
        mail_account_id INTEGER,
        sender TEXT,
        subject TEXT,
        body TEXT,
        is_read INTEGER,
        folder TEXT,
        date TEXT,
        attachments TEXT
      )
    ''');
  }

  Future<void> saveEmails(List<EmailModel> emails) async {
    final db = await database;
    if (db == null) return;

    final batch = db.batch();
    for (final email in emails) {
      batch.insert(
        'emails',
        email.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<EmailModel>> getEmails(int accountId, String folder) async {
    final db = await database;
    if (db == null) return const [];

    final maps = await db.query(
      'emails',
      where: 'mail_account_id = ? AND folder = ?',
      whereArgs: [accountId, folder],
      orderBy: 'date DESC',
    );

    return maps.map(EmailModel.fromJson).toList();
  }

  Future<void> deleteEmail(int id) async {
    final db = await database;
    if (db == null) return;
    await db.delete('emails', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> moveEmail(int id, String folder) async {
    final db = await database;
    if (db == null) return;
    await db.update(
      'emails',
      {'folder': folder},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateReadStatus(int id, bool isRead) async {
    final db = await database;
    if (db == null) return;
    await db.update(
      'emails',
      {'is_read': isRead ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
