import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'presentation/screens/contact_detail_screen.dart';
import 'presentation/screens/contact_form_screen.dart';
import 'presentation/screens/contact_list_screen.dart';

final router = GoRouter(routes: [
  GoRoute(path: '/', builder: (_, __) => const ContactListScreen()),
  GoRoute(path: '/contacts/new', builder: (_, __) => const ContactFormScreen()),
  GoRoute(path: '/contacts/:id',
      builder: (_, s) => ContactDetailScreen(id: int.parse(s.pathParameters['id']!))),
  GoRoute(path: '/contacts/:id/edit',
      builder: (_, s) => ContactFormScreen(id: int.parse(s.pathParameters['id']!))),
]);

void main() => runApp(const ProviderScope(child: ContactsApp()));

class ContactsApp extends StatelessWidget {
  const ContactsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: 'Contacts Manager',
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
        routerConfig: router,
      );
}
