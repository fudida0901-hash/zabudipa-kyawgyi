import 'dart:convert';

import 'package:sqflite/sqflite.dart';

class LocalDatabase {
  LocalDatabase({String? databasePath}) : _databasePath = databasePath;

  static const _name = 'tea_stock_manager.db';
  final String? _databasePath;
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await openDatabase(
      _databasePath ?? '${await getDatabasesPath()}/$_name',
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE pending_stock_movements (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            idempotency_key TEXT NOT NULL UNIQUE,
            payload TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending',
            attempts INTEGER NOT NULL DEFAULT 0,
            last_error TEXT,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE app_cache (
            cache_key TEXT PRIMARY KEY,
            json_value TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
      onOpen: (db) async {
        // A process killed during synchronization must not leave a record
        // permanently locked out of the next retry.
        await db.update(
          'pending_stock_movements',
          {'status': 'pending'},
          where: "status = 'syncing'",
        );
      },
    );
    return _database!;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<void> putCache(String key, Object value) async {
    final db = await database;
    await db.insert(
      'app_cache',
      {
        'cache_key': key,
        'json_value': jsonEncode(value),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Object?> getCache(String key) async {
    final rows = await (await database).query(
      'app_cache',
      columns: ['json_value'],
      where: 'cache_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.first['json_value']! as String);
  }

  Future<int> enqueueStockMovement(Map<String, dynamic> payload) async {
    final db = await database;
    return db.insert(
      'pending_stock_movements',
      {
        'idempotency_key': payload['idempotencyKey'],
        'payload': jsonEncode(payload),
        'status': 'pending',
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<Map<String, dynamic>?> claimNextStockMovement() async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'pending_stock_movements',
        where: "status = 'pending'",
        orderBy: 'id ASC',
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final row = rows.first;
      await txn.update(
        'pending_stock_movements',
        {
          'status': 'syncing',
          'attempts': (row['attempts'] as int) + 1,
        },
        where: 'id = ? AND status = ?',
        whereArgs: [row['id'], 'pending'],
      );
      return {
        'id': row['id'],
        'payload': Map<String, dynamic>.from(
          jsonDecode(row['payload']! as String) as Map,
        ),
      };
    });
  }

  Future<void> markStockMovementSynced(int id) async {
    await (await database).update(
      'pending_stock_movements',
      {'status': 'synced', 'last_error': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markStockMovementPending(int id, String error) async {
    await (await database).update(
      'pending_stock_movements',
      {'status': 'pending', 'last_error': error},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markStockMovementFailed(int id, String error) async {
    await (await database).update(
      'pending_stock_movements',
      {'status': 'failed', 'last_error': error},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> pendingStockMovementCount() async {
    final rows = await (await database).rawQuery(
      "SELECT COUNT(*) AS count FROM pending_stock_movements WHERE status IN ('pending', 'syncing')",
    );
    return (rows.first['count'] as int?) ?? 0;
  }
}
