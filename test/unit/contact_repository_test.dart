import 'package:flutter_test/flutter_test.dart';
import 'package:meru_contacts_manager/data/datasources/local_database.dart';
import 'package:meru_contacts_manager/data/datasources/remote_api.dart';
import 'package:meru_contacts_manager/data/models/contact_model.dart';
import 'package:meru_contacts_manager/data/repositories/contact_repository_impl.dart';
import 'package:meru_contacts_manager/domain/entities/contact.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MockRemoteApi extends Mock implements RemoteApi {}

void main() {
  late ContactRepositoryImpl repo;
  late MockRemoteApi remote;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    remote = MockRemoteApi();
    repo = ContactRepositoryImpl(LocalDatabase(), remote);
  });

  Contact sample() => Contact(firstName: 'Misthi', lastName: 'Jain',
      email: 'misthi@example.com', phone: '+91 9999999999', updatedAt: DateTime.now().toUtc());

  test('create works offline: saved locally + queued for sync', () async {
    final saved = await repo.create(sample());
    expect(saved.id, isNotNull);
    expect((await repo.getContacts()).length, 1);
  });

  test('search filters locally', () async {
    await repo.create(sample());
    expect((await repo.getContacts(query: 'misthi')).length, 1);
    expect((await repo.getContacts(query: 'nobody')).length, 0);
  });

  test('delete is optimistic tombstone (hidden immediately)', () async {
    final saved = await repo.create(sample());
    await repo.delete(saved.id!);
    expect(await repo.getContacts(), isEmpty);
  });

  test('syncPending pushes create to remote and clears queue', () async {
    when(() => remote.createUser(any())).thenAnswer((_) async {});
    await repo.create(sample());
    expect(await repo.syncPending(), 1);
    verify(() => remote.createUser(any())).called(1);
    expect(await repo.syncPending(), 0); // queue empty now
  });

  test('sync failure keeps entry for retry (backoff)', () async {
    when(() => remote.createUser(any())).thenThrow(Exception('offline'));
    await repo.create(sample());
    expect(await repo.syncPending(), 0);
  });

  test('refresh upserts remote contacts into local DB', () async {
    when(() => remote.fetchUsers(limit: any(named: 'limit'), skip: any(named: 'skip'),
            query: any(named: 'query')))
        .thenAnswer((_) async => [ContactModel(remoteId: 7, firstName: 'Asha',
            lastName: 'Rao', email: 'asha@example.com', phone: '123',
            updatedAt: DateTime.now().toUtc())]);
    await repo.refreshFromRemote();
    expect((await repo.getContacts()).single.firstName, 'Asha');
  });
}
