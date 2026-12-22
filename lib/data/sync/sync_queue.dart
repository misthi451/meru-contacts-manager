import 'dart:math';
import 'package:sqflite/sqflite.dart';

enum SyncOperation { create, update, delete }

/// One pending change. Per-row status lets UI show "sync pending" badges.
class SyncEntry {
  final int id, contactId, attempts;
  final SyncOperation operation;
  final String status;
  final DateTime? nextRetryAt;
  const SyncEntry({required this.id, required this.contactId, required this.operation,
    required this.status, required this.attempts, this.nextRetryAt});
  factory SyncEntry.fromDb(Map<String, Object?> r) => SyncEntry(
        id: r['id'] as int, contactId: r['contact_id'] as int,
        operation: SyncOperation.values.byName(r['operation'] as String),
        status: r['status'] as String, attempts: r['attempts'] as int,
        nextRetryAt: r['next_retry_at'] == null ? null : DateTime.parse(r['next_retry_at'] as String));
}

/// Exponential backoff: 2s, 4s, 8s ... capped at 5 min, with jitter.
Duration backoffFor(int attempts, {Random? random}) {
  final base = min(300, pow(2, attempts + 1).toInt()); // seconds
  final jitter = (random ?? Random()).nextInt(1000); // ms
  return Duration(seconds: base, milliseconds: jitter);
}

/// Queue operations on the sync_queue table.
class SyncQueue {
  final Future<Database> Function() _db;
  SyncQueue(this._db);

  /// Enqueue, collapsing redundant ops for the same contact:
  /// edit-then-delete offline -> only delete remains (delete wins);
  /// create-then-delete offline -> both cancel out (never existed remotely).
  Future<void> enqueue(int contactId, SyncOperation op) async {
    final db = await _db();
    final existing = await db.query('sync_queue',
        where: 'contact_id=? AND status IN (?,?)', whereArgs: [contactId, 'pending', 'failed']);
    final ops = existing.map((r) => r['operation'] as String).toSet();
    if (op == SyncOperation.delete && ops.contains('create')) {
      await db.delete('sync_queue', where: 'contact_id=?', whereArgs: [contactId]);
      return; // nothing to sync: contact never reached server
    }
    if (op == SyncOperation.delete) {
      await db.delete('sync_queue',
          where: 'contact_id=? AND operation=?', whereArgs: [contactId, 'update']);
    }
    if (op == SyncOperation.update && ops.contains('create')) return; // create carries latest data
    await db.insert('sync_queue', {
      'contact_id': contactId, 'operation': op.name, 'status': 'pending',
      'attempts': 0, 'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<SyncEntry>> dueEntries() async {
    final db = await _db();
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await db.query('sync_queue',
        where: "status IN ('pending','failed') AND (next_retry_at IS NULL OR next_retry_at<=?)",
        whereArgs: [now], orderBy: 'created_at ASC');
    return rows.map(SyncEntry.fromDb).toList();
  }

  Future<void> markDone(int id) async =>
      (await _db()).delete('sync_queue', where: 'id=?', whereArgs: [id]);

  Future<void> markFailed(SyncEntry e) async {
    final attempts = e.attempts + 1;
    await (await _db()).update('sync_queue', {
      'status': 'failed', 'attempts': attempts,
      'next_retry_at': DateTime.now().toUtc().add(backoffFor(attempts)).toIso8601String(),
    }, where: 'id=?', whereArgs: [e.id]);
  }

  Future<Set<int>> pendingContactIds() async {
    final rows = await (await _db()).query('sync_queue', columns: ['contact_id']);
    return rows.map((r) => r['contact_id'] as int).toSet();
  }
}
