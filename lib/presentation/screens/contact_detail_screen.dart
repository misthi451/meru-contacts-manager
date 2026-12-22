import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/contact_providers.dart';

class ContactDetailScreen extends ConsumerWidget {
  final int id;
  const ContactDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Contact Detail'), actions: [
        IconButton(icon: const Icon(Icons.edit),
            onPressed: () => context.push('/contacts/$id/edit')),
        IconButton(icon: const Icon(Icons.delete), onPressed: () async {
          await repo.delete(id); // optimistic tombstone
          repo.syncPending();
          if (context.mounted) context.pop();
        }),
      ]),
      body: FutureBuilder(
        future: repo.getById(id),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final c = snap.data!;
          return ListView(padding: const EdgeInsets.all(24), children: [
            CircleAvatar(radius: 48,
                backgroundImage: c.imageUrl == null ? null : NetworkImage(c.imageUrl!),
                child: c.imageUrl == null ? Text(c.firstName[0], style: const TextStyle(fontSize: 36)) : null),
            const SizedBox(height: 16),
            Text(c.fullName, style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center),
            ListTile(leading: const Icon(Icons.email), title: Text(c.email)),
            ListTile(leading: const Icon(Icons.phone), title: Text(c.phone)),
            ListTile(leading: const Icon(Icons.sync),
                title: Text('Last updated: ${c.updatedAt.toLocal()}')),
          ]);
        },
      ),
    );
  }
}
