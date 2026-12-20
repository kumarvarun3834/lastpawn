import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'firebase_helper.dart';

/// DatabaseHelper manages local SQLite in-app data storage for LastPawn
/// (Offline match history, game archives, and user cache).
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDb();
    return _database!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'lastpawn_local.db');

    return await openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE local_matches (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        opponent TEXT NOT NULL,
        result TEXT NOT NULL,
        pgn TEXT NOT NULL,
        timeControl TEXT NOT NULL,
        date TEXT NOT NULL
      )
    ''');
    debugPrint('[DatabaseHelper] Created local_matches SQLite table');
  }

  /// Insert a match record locally into SQLite (Restricted to signed-in users)
  Future<int> insertLocalMatch({
    required String opponent,
    required String result,
    required String pgn,
    required String timeControl,
    required String date,
  }) async {
    if (FirebaseHelper().isAnonymous) {
      debugPrint(
        '[DatabaseHelper] Anonymous guest users are not allowed local database storage. Match skipped.',
      );
      return -1;
    }

    final db = await database;
    try {
      final id = await db.insert('local_matches', {
        'opponent': opponent,
        'result': result,
        'pgn': pgn,
        'timeControl': timeControl,
        'date': date,
      });
      debugPrint('[DatabaseHelper] Inserted local match ID: $id');
      return id;
    } catch (e) {
      debugPrint('[DatabaseHelper] Insert Match Error: $e');
      return -1;
    }
  }

  /// Retrieve all local matches from SQLite
  Future<List<Map<String, dynamic>>> getLocalMatches() async {
    final db = await database;
    try {
      final results = await db.query('local_matches', orderBy: 'id DESC');
      return results;
    } catch (e) {
      debugPrint('[DatabaseHelper] Get Matches Error: $e');
      return [];
    }
  }

  /// Clear all local matches
  Future<void> clearLocalMatches() async {
    final db = await database;
    try {
      await db.delete('local_matches');
      debugPrint('[DatabaseHelper] Cleared all local matches');
    } catch (e) {
      debugPrint('[DatabaseHelper] Clear Matches Error: $e');
    }
  }
}
