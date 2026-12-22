import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/entities/contact.dart';
import '../providers/contact_providers.dart';

/// Create/edit form with validation. Saves locally first (offline-safe),
/// sync happens via queue.
class ContactFormScreen extends ConsumerStatefulWidget {
  final int? id; // null = create
  const ContactFormScreen({super.key, this.id});
  @override ConsumerState<ContactFormScreen> createState() => _State();
}

class _State extends ConsumerState<ContactFormScreen> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController(), _last = TextEditingController();
  final _email = TextEditingController(), _phone = TextEditingController();
  Contact? _existing;

  @override
  void initState() {
    super.initState();
    if (widget.id != null) {
      ref.read(repositoryProvider).getById(widget.id!).then((c) {
        if (c == null) return;
        setState(() { _existing = c; _first.text = c.firstName; _last.text = c.lastName;
          _email.text = c.email; _phone.text = c.phone; });
      });
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;
  String? _emailValid(String? v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v ?? '') ? null : 'Invalid email';
  String? _phoneValid(String? v) =>
      RegExp(r'^[+\d][\d\s-]{6,}$').hasMatch(v ?? '') ? null : 'Invalid phone';

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(repositoryProvider);
    final contact = Contact(id: _existing?.id, remoteId: _existing?.remoteId,
        firstName: _first.text.trim(), lastName: _last.text.trim(),
        email: _email.text.trim(), phone: _phone.text.trim(),
        imageUrl: _existing?.imageUrl, updatedAt: DateTime.now().toUtc());
    if (_existing == null) { await repo.create(contact); } else { await repo.update(contact); }
    repo.syncPending(); // fire-and-forget; queue retries if offline
    ref.invalidate(contactListProvider);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.id == null ? 'New Contact' : 'Edit Contact')),
        body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(controller: _first, decoration: const InputDecoration(labelText: 'First name'), validator: _required),
          TextFormField(controller: _last, decoration: const InputDecoration(labelText: 'Last name'), validator: _required),
          TextFormField(controller: _email, decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress, validator: _emailValid),
          TextFormField(controller: _phone, decoration: const InputDecoration(labelText: 'Phone'),
              keyboardType: TextInputType.phone, validator: _phoneValid),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ])),
      );
}
