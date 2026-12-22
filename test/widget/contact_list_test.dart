import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meru_contacts_manager/domain/entities/contact.dart';
import 'package:meru_contacts_manager/domain/repositories/contact_repository.dart';
import 'package:meru_contacts_manager/presentation/providers/contact_providers.dart';
import 'package:meru_contacts_manager/presentation/screens/contact_list_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements ContactRepository {}

void main() {
  testWidgets('list shows contacts and search field', (tester) async {
    final repo = MockRepo();
    when(() => repo.refreshFromRemote(limit: any(named: 'limit'),
        skip: any(named: 'skip'), query: any(named: 'query'))).thenAnswer((_) async {});
    when(() => repo.getContacts(limit: any(named: 'limit'),
        offset: any(named: 'offset'), query: any(named: 'query')))
        .thenAnswer((_) async => [Contact(id: 1, firstName: 'Misthi', lastName: 'Jain',
            email: 'm@example.com', phone: '999', updatedAt: DateTime.now())]);

    await tester.pumpWidget(ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: ContactListScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Misthi Jain'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
