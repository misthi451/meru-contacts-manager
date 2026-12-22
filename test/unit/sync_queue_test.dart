import 'package:flutter_test/flutter_test.dart';
import 'package:meru_contacts_manager/data/sync/sync_queue.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late SyncQueue queue;

  setUp(() async {
    sqfliteFfiInit();
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute('''CREATE TABLE sync_queue(id INTEGER PRIMARY KEY AUTOINCREMENT,
      contact_id INTEGER, operation TEXT, status TEXT DEFAULT 'pending',
      attempts INTEGER DEFAULT 0, next_retry_at TEXT, created_at TEXT)''');
    queue = SyncQueue(() async => db);
  });
  tearDown(() => db.close());

  test('backoff grows exponentially and caps at 5 min', () {
    expect(backoffFor(0).inSeconds, lessThanOrEqualTo(3));
    expect(backoffFor(3).inSeconds, greaterThan(backoffFor(1).inSeconds));
    expect(backoffFor(20).inSeconds, lessThanOrEqualTo(301));
  });

  test('edit-then-delete offline collapses to delete only', () async {
    await queue.enqueue(1, SyncOperation.update);
    await queue.enqueue(1, SyncOperation.delete);
    final due = await queue.dueEntries();
    expect(due.length, 1);
    expect(due.first.operation, SyncOperation.delete);
  });

  test('create-then-delete offline cancels out (never synced)', () async {
    await queue.enqueue(2, SyncOperation.create);
    await queue.enqueue(2, SyncOperation.delete);
    expect(await queue.dueEntries(), isEmpty);
  });

  test('failed entry is rescheduled with backoff, not due immediately', () async {
    await queue.enqueue(3, SyncOperation.create);
    final entry = (await queue.dueEntries()).first;
    await queue.markFailed(entry);
    expect(await queue.dueEntries(), isEmpty);
  });
}
