import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite database: contacts (source of truth) + sync_queue.
class LocalDatabase {
  Database? _db;
  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'contacts.db');
    return openDatabase(path, version: 1, onCreate: (db, _) async {
      await db.execute('''
        CREATE TABLE contacts(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          remote_id INTEGER UNIQUE,
          first_name TEXT NOT NULL, last_name TEXT NOT NULL,
          email TEXT NOT NULL, phone TEXT NOT NULL, image_url TEXT,
          updated_at TEXT NOT NULL, deleted INTEGER NOT NULL DEFAULT 0)''');
      await db.execute('''
        CREATE TABLE sync_queue(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          contact_id INTEGER NOT NULL,
          operation TEXT NOT NULL,           -- create | update | delete
          status TEXT NOT NULL DEFAULT 'pending', -- pending|syncing|done|failed
          attempts INTEGER NOT NULL DEFAULT 0,
          next_retry_at TEXT,
          created_at TEXT NOT NULL)''');
      await db.execute('CREATE INDEX idx_contacts_name ON contacts(first_name,last_name)');
    });
  }
}
