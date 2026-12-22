import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/contact_providers.dart';

class ContactListScreen extends ConsumerStatefulWidget {
  const ContactListScreen({super.key});
  @override ConsumerState<ContactListScreen> createState() => _State();
}

class _State extends ConsumerState<ContactListScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
        ref.read(contactListProvider.notifier).loadMore(); // infinite scroll
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(connectivitySyncProvider);
    final contacts = ref.watch(contactListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Contacts')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/contacts/new'),
        child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(
                hintText: 'Search name or email', prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder()),
            onChanged: ref.read(searchQueryProvider.notifier).onChanged, // debounced
          ),
        ),
        Expanded(child: contacts.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Something went wrong: $e')),
          data: (list) => list.isEmpty
              ? const Center(child: Text('No contacts. Works offline too!'))
              : RefreshIndicator(
                  onRefresh: () async => ref.invalidate(contactListProvider),
                  child: ListView.builder(
                    controller: _scroll,
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final c = list[i];
                      return Dismissible(
                        key: ValueKey(c.id),
                        direction: DismissDirection.endToStart,
                        background: Container(color: Colors.red,
                            alignment: Alignment.centerRight,
                            child: const Padding(padding: EdgeInsets.all(16),
                                child: Icon(Icons.delete, color: Colors.white))),
                        onDismissed: (_) =>
                            ref.read(contactListProvider.notifier).deleteContact(c),
                        child: ListTile(
                          leading: CircleAvatar(
                              backgroundImage: c.imageUrl == null ? null : NetworkImage(c.imageUrl!),
                              child: c.imageUrl == null ? Text(c.firstName[0]) : null),
                          title: Text(c.fullName),
                          subtitle: Text('${c.email}\n${c.phone}'),
                          isThreeLine: true,
                          onTap: () => context.push('/contacts/${c.id}'),
                        ),
                      );
                    },
                  ),
                ),
        )),
      ]),
    );
  }
}
