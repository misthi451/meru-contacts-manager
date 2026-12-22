import '../entities/contact.dart';

/// Repository interface (domain layer). UI depends only on this.
/// Local DB is the source of truth; remote API only feeds sync.
abstract class ContactRepository {
  /// Paginated, optionally searched contacts from local DB.
  Future<List<Contact>> getContacts({int limit = 30, int offset = 0, String query = ''});
  Future<Contact?> getById(int id);
  Future<Contact> create(Contact contact);   // local insert + sync-queue entry
  Future<Contact> update(Contact contact);   // local update + sync-queue entry
  Future<void> delete(int id);               // optimistic tombstone + sync entry
  /// Pull remote page into local DB (upsert, respecting local tombstones).
  Future<void> refreshFromRemote({int limit = 30, int skip = 0, String query = ''});
  /// Drain sync queue with exponential backoff. Returns synced count.
  Future<int> syncPending();
}
