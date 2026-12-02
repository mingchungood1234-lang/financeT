import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'api_client.dart';

/// Persistent SQLite offline queue for captured Android notifications & webhooks.
/// Flushes queued events with exponential backoff when connectivity is restored.
class OfflineSyncQueue {
  OfflineSyncQueue(this._dio);

  final Dio _dio;
  Database? _db;
  Timer? _retryTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isFlushing = false;

  Future<Database> _openDb() async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'financet_offline_queue.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE pending_events (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            endpoint TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            retry_count INTEGER NOT NULL DEFAULT 0,
            next_attempt_at INTEGER NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> initialize() async {
    await _openDb();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) {
        flushPending();
      }
    });
    await flushPending();
  }

  Future<void> enqueue({
    required String endpoint,
    required Map<String, dynamic> payload,
  }) async {
    final db = await _openDb();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert('pending_events', {
      'endpoint': endpoint,
      'payload_json': jsonEncode(payload),
      'retry_count': 0,
      'next_attempt_at': now,
      'created_at': now,
    });
    unawaited(flushPending());
  }

  Future<int> pendingCount() async {
    final db = await _openDb();
    final res = await db.rawQuery('SELECT COUNT(*) as cnt FROM pending_events');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<void> flushPending() async {
    if (_isFlushing) return;
    _isFlushing = true;

    try {
      final db = await _openDb();
      final now = DateTime.now().millisecondsSinceEpoch;
      final rows = await db.query(
        'pending_events',
        where: 'next_attempt_at <= ?',
        whereArgs: [now],
        orderBy: 'created_at ASC',
        limit: 25,
      );

      for (final row in rows) {
        final id = row['id'] as int;
        final endpoint = row['endpoint'] as String;
        final payload = jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
        final retryCount = row['retry_count'] as int;

        try {
          await _dio.post(endpoint, data: payload);
          await db.delete('pending_events', where: 'id = ?', whereArgs: [id]);
        } catch (_) {
          // Exponential backoff: 2s, 4s, 8s, 16s ... capped at 300s (5 minutes)
          final nextRetry = retryCount + 1;
          final delaySeconds = min(pow(2, nextRetry).toInt(), 300);
          final nextAttemptAt =
              DateTime.now().millisecondsSinceEpoch + (delaySeconds * 1000);

          await db.update(
            'pending_events',
            {
              'retry_count': nextRetry,
              'next_attempt_at': nextAttemptAt,
            },
            where: 'id = ?',
            whereArgs: [id],
          );

          _scheduleRetry(Duration(seconds: delaySeconds));
        }
      }
    } finally {
      _isFlushing = false;
    }
  }

  void _scheduleRetry(Duration delay) {
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      flushPending();
    });
  }

  void dispose() {
    _retryTimer?.cancel();
    _connectivitySub?.cancel();
  }
}

final offlineSyncQueueProvider = Provider<OfflineSyncQueue>((ref) {
  final queue = OfflineSyncQueue(ref.watch(apiClientProvider));
  ref.onDispose(queue.dispose);
  return queue;
});
