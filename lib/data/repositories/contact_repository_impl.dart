import '../../domain/entities/contact.dart';
import '../../domain/repositories/contact_repository.dart';
import '../datasources/local_database.dart';
import '../datasources/remote_api.dart';
import '../models/contact_model.dart';
import '../sync/sync_queue.dart';

/// Offline-first repository: reads/writes always hit SQLite first
/// (source of truth); network only via refresh + sync queue drain.
class ContactRepositoryImpl implements ContactRepository {
  final LocalDatabase _local;
  final RemoteApi _remote;
  final SyncQueue _queue;
  ContactRepositoryImpl(this._local, this._remote) : _queue = SyncQueue(() => _local.db);

  @override
  Future<List<Contact>> getContacts({int limit = 30, int offset = 0, String query = ''}) async {
    final db = await _local.db;
    final q = '%${query.toLowerCase()}%';
    final rows = await db.query('contacts',
        where: query.isEmpty
            ? 'deleted=0'
            : 'deleted=0 AND (lower(first_name) LIKE ? OR lower(last_name) LIKE ? OR lower(email) LIKE ?)',
        whereArgs: query.isEmpty ? null : [q, q, q],
        orderBy: 'first_name ASC', limit: limit, offset: offset);
    return rows.map(ContactModel.fromDb).toList();
  }

  @override
  Future<Contact?> getById(int id) async {
    final rows = await (await _local.db).query('contacts', where: 'id=?', whereArgs: [id]);
    return rows.isEmpty ? null : ContactModel.fromDb(rows.first);
  }

  @override
  Future<Contact> create(Contact c) async {
    final db = await _local.db;
    final model = ContactModel.fromEntity(c.copyWith(updatedAt: DateTime.now().toUtc()));
    final id = await db.insert('contacts', model.toDb());
    await _queue.enqueue(id, SyncOperation.create);
    return model.copyWith(id: id);
  }

  @override
  Future<Contact> update(Contact c) async {
    final db = await _local.db;
    final model = ContactModel.fromEntity(c.copyWith(updatedAt: DateTime.now().toUtc()));
    await db.update('contacts', model.toDb(), where: 'id=?', whereArgs: [c.id]);
    await _queue.enqueue(c.id!, SyncOperation.update);
    return model;
  }

  /// Optimistic delete: tombstone immediately (UI updates instantly),
  /// hard-delete locally only after server acknowledges.
  @override
  Future<void> delete(int id) async {
    final db = await _local.db;
    await db.update('contacts', {'deleted': 1}, where: 'id=?', whereArgs: [id]);
    await _queue.enqueue(id, SyncOperation.delete);
  }

  @override
  Future<void> refreshFromRemote({int limit = 30, int skip = 0, String query = ''}) async {
    final remote = await _remote.fetchUsers(limit: limit, skip: skip, query: query);
    final db = await _local.db;
    final pending = await _queue.pendingContactIds();
    await db.transaction((txn) async {
      for (final c in remote) {
        final existing = await txn.query('contacts',
            where: 'remote_id=?', whereArgs: [c.remoteId]);
        if (existing.isEmpty) {
          await txn.insert('contacts', c.toDb());
        } else {
          final localId = existing.first['id'] as int;
          // Conflict rule: unsynced local change wins over remote refresh.
          if (!pending.contains(localId) && existing.first['deleted'] == 0) {
            await txn.update('contacts', c.toDb(), where: 'id=?', whereArgs: [localId]);
          }
        }
      }
    });
  }

  @override
  Future<int> syncPending() async {
    var synced = 0;
    for (final entry in await _queue.dueEntries()) {
      try {
        final contact = await getById(entry.contactId);
        if (contact == null) { await _queue.markDone(entry.id); continue; }
        final model = ContactModel.fromEntity(contact);
        switch (entry.operation) {
          case SyncOperation.create: await _remote.createUser(model);
          case SyncOperation.update:
            if (model.remoteId != null) await _remote.updateUser(model);
          case SyncOperation.delete:
            if (model.remoteId != null) await _remote.deleteUser(model.remoteId!);
            await (await _local.db).delete('contacts', where: 'id=?', whereArgs: [entry.contactId]);
        }
        await _queue.markDone(entry.id);
        synced++;
      } catch (_) {
        await _queue.markFailed(entry); // exponential backoff, retry later
      }
    }
    return synced;
  }
}
