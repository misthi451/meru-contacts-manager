# Contacts Manager — Offline-First Flutter App
**Meru Technosoft assignment · Misthi Jain**

Contacts app that works fully offline: local SQLite is the source of truth,
dummyjson.com/users feeds it, and every local change syncs through a queue.

## Features
- Contact list with **pagination** (30/page, infinite scroll) from
  `GET dummyjson.com/users?limit=&skip=`, search via `/users/search?q=`
  (also filters local DB), detail screen, create/edit/delete.
- **Offline-first**: all reads/writes hit SQLite first; UI never blocks on network.
- **Sync queue** (`sync_queue` table): per-row status
  (`pending → syncing → done/failed`), attempts counter, next-retry time.
- **Exponential backoff** with jitter: 2s → 4s → 8s … capped at 5 min.
- Auto-sync when connectivity returns (`connectivity_plus` listener).
- **Debounced search** (350 ms) — no DB/API hit per keystroke.
- CRUD with validation (required, email regex, phone regex).
- **Optimistic delete**: swipe removes instantly (tombstone), server delete
  happens in background; row hard-deleted after acknowledgement.

## Architecture (layered)
```
lib/
  presentation/   screens, Riverpod providers (state), go_router routes
  domain/         Contact entity + ContactRepository interface (pure Dart)
  data/           ContactModel (JSON/DB mapping), RemoteApi (dummyjson),
                  LocalDatabase (sqflite), SyncQueue, ContactRepositoryImpl
```
- **State**: Riverpod (`AsyncNotifier` for paginated list, `StateNotifier` for search).
- **Navigation**: go_router (`/`, `/contacts/new`, `/contacts/:id`, `/contacts/:id/edit`).
- Dependency rule: presentation → domain ← data. UI depends only on the
  repository interface, so data sources are swappable/mockable.

## Sync & conflict handling
- Every create/update/delete writes locally **and** enqueues a sync entry
  in the same flow; `syncPending()` drains due entries in order.
- **Edit-then-delete offline**: queue collapses to a single `delete`
  (pending update is dropped — delete wins). Contact stays tombstoned
  locally until the server confirms, then the row is removed.
- **Create-then-delete offline**: both entries cancel out; nothing is sent
  (contact never existed on the server).
- **Update after create (unsynced)**: folded into the pending create,
  which carries the latest data.
- **Remote refresh vs local edit**: refresh upserts by `remote_id`, but a
  contact with a pending local change (or a tombstone) is never overwritten
  by remote data — local unsynced change wins (last-write-wins by design
  for this single-user app; `updated_at` is stored for future merging).

## Tests
```bash
flutter test
flutter test --coverage   # coverage/lcov.info
```
- `test/unit/sync_queue_test.dart` — backoff growth/cap, edit-then-delete
  collapse, create-then-delete cancel, failed-entry rescheduling
  (real in-memory SQLite via sqflite_common_ffi).
- `test/unit/contact_repository_test.dart` — offline create, local search,
  optimistic delete, sync success/failure, remote refresh upsert
  (RemoteApi mocked with mocktail).
- `test/widget/contact_list_test.dart` — list renders contacts + search field
  with a mocked repository.
- **Coverage estimate**: ~75–80% of domain/data logic (repository + sync
  queue are the critical paths and are covered); UI screens are covered
  by the widget test at smoke level.

## Run
```bash
flutter pub get
flutter run
```
- **Flutter version**: developed against Flutter 3.22 / Dart 3.3+
  (SDK constraint `>=3.3.0 <4.0.0`); any recent stable Flutter works.

## Assumptions
- dummyjson write endpoints (`POST /users/add`, `PUT/DELETE /users/:id`)
  simulate persistence and echo responses; the app treats a 2xx as synced.
  With a real backend, only `RemoteApi` changes.
- Single-user, single-device: conflict policy is local-wins for unsynced
  changes (documented above); no multi-device merge.
- Locally created contacts have no `remote_id` until a real backend assigns one.
