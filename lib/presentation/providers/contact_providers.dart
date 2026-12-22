import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/local_database.dart';
import '../../data/datasources/remote_api.dart';
import '../../data/repositories/contact_repository_impl.dart';
import '../../domain/entities/contact.dart';
import '../../domain/repositories/contact_repository.dart';

final repositoryProvider = Provider<ContactRepository>(
    (ref) => ContactRepositoryImpl(LocalDatabase(), RemoteApi()));

/// Search query with 350ms debounce (avoids a DB/API hit per keystroke).
class SearchQuery extends StateNotifier<String> {
  Timer? _timer;
  SearchQuery() : super('');
  void onChanged(String value) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 350), () => state = value.trim());
  }
  @override void dispose() { _timer?.cancel(); super.dispose(); }
}
final searchQueryProvider =
    StateNotifierProvider<SearchQuery, String>((ref) => SearchQuery());

/// Paginated contact list. Loads page 1 from DB, refreshes from API,
/// appends pages on scroll (loadMore).
class ContactListNotifier extends AsyncNotifier<List<Contact>> {
  static const pageSize = 30;
  int _offset = 0;
  bool _hasMore = true;

  @override
  Future<List<Contact>> build() async {
    final repo = ref.watch(repositoryProvider);
    final query = ref.watch(searchQueryProvider);
    _offset = 0; _hasMore = true;
    // Online: pull fresh page into DB first; offline: DB still serves UI.
    try { await repo.refreshFromRemote(limit: pageSize, query: query); } catch (_) {}
    final page = await repo.getContacts(limit: pageSize, query: query);
    _offset = page.length;
    _hasMore = page.length == pageSize;
    return page;
  }

  Future<void> loadMore() async {
    if (!_hasMore || state.isLoading) return;
    final repo = ref.read(repositoryProvider);
    final query = ref.read(searchQueryProvider);
    try { await repo.refreshFromRemote(limit: pageSize, skip: _offset, query: query); } catch (_) {}
    final page = await repo.getContacts(limit: pageSize, offset: _offset, query: query);
    _offset += page.length;
    _hasMore = page.length == pageSize;
    state = AsyncData([...state.value ?? [], ...page]);
  }

  Future<void> deleteContact(Contact c) async {
    // Optimistic: remove from UI now, sync in background.
    state = AsyncData((state.value ?? []).where((x) => x.id != c.id).toList());
    await ref.read(repositoryProvider).delete(c.id!);
    unawaited(ref.read(repositoryProvider).syncPending());
  }
}
final contactListProvider =
    AsyncNotifierProvider<ContactListNotifier, List<Contact>>(ContactListNotifier.new);

/// Auto-sync when connectivity returns.
final connectivitySyncProvider = Provider<void>((ref) {
  final sub = Connectivity().onConnectivityChanged.listen((results) {
    if (!results.contains(ConnectivityResult.none)) {
      ref.read(repositoryProvider).syncPending();
    }
  });
  ref.onDispose(sub.cancel);
});
