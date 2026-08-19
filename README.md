# Task Manager

An offline-first task manager built with Flutter, Cloud Firestore and Hive.

Every read the UI performs comes from local storage, so the app launches
instantly, works with no connection, and never spends a Firestore read on
searching or filtering. Writes land on the device first and are reconciled with
Firestore in the background.

---

## Getting started

```bash
flutter pub get

# Generate real Firebase credentials (overwrites lib/firebase_options.dart)
dart pub global activate flutterfire_cli
flutterfire configure --project=<your-firebase-project-id>

flutter run
```

`lib/firebase_options.dart` ships with **placeholder** credentials. Until
`flutterfire configure` replaces them the app detects this, skips Firebase
initialisation, and runs local-only — every screen still works, the sync badge
just reads **Local**. The same fallback applies if Firebase is unreachable at
startup, so a bad network can never block the app from opening.

Deploy the starter security rules with:

```bash
firebase deploy --only firestore:rules   # uses firestore.rules
```

Requires an `(default)` Firestore database and a `tasks` collection (created
automatically on the first write).

---

## Architecture

```
lib/
├── main.dart                     Entry point — hands off to AppBootstrap
├── bootstrap.dart                Composition root — builds the dependency graph
├── app.dart                      Startup shell, splash swap, theming
├── firebase_options.dart         Placeholder credentials (replace via flutterfire)
├── core/
│   ├── errors/app_exception.dart Single failure type the UI understands
│   ├── theme/app_theme.dart      Material 3 design tokens, light + dark
│   └── utils/date_formatting.dart
├── data/
│   ├── models/                   Task, TaskPriority, TaskQuery
│   ├── local/                    Hive persistent cache
│   ├── remote/                   Cloud Firestore data source
│   └── repositories/             Offline-first repository + sync engine
├── services/                     Connectivity, Firebase bootstrap
└── presentation/
    ├── providers/                ChangeNotifiers (all business logic)
    ├── screens/                  Splash, List, Add/Edit, Details
    └── widgets/                  Card, filter bar, sync indicator, state views
```

**Layering rule:** widgets render state and raise callbacks. They never touch a
data source, never decide what to filter, and never know whether the app is
online. `TaskProvider` owns all of that; `TaskRepository` owns persistence and
sync; the data sources own their infrastructure and translate their errors into
`AppException`.

| Concern           | Choice                                              |
| ----------------- | --------------------------------------------------- |
| State management  | `provider` (`ChangeNotifier`)                       |
| Local persistence | `hive_ce` — JSON documents, no generated adapters   |
| Remote            | `cloud_firestore`                                   |
| Connectivity      | `connectivity_plus`                                 |

---

## Offline-first behaviour

`Task` carries two local-only flags that never reach Firestore:

- `isSynced` — `false` while the row holds changes the server has not accepted.
- `isDeleted` — a tombstone; hidden from the UI, kept until the remote delete
  is confirmed, so deletions survive a restart just like edits do.

### Write path

1. Write to Hive with `isSynced: false` and a fresh `updatedAt`. The caller's
   future completes here, so the UI never waits on the network.
2. Opportunistically push that single row if the device is online.
3. If the push fails, the row simply stays pending — no error is shown, because
   nothing was lost.

### Sync pass

Triggered on startup, whenever connectivity returns, on pull-to-refresh, and by
tapping the sync badge.

- **Push** — pending rows go up in one batched write; tombstones are deleted
  and then purged locally. Document ids are the local task ids, which makes
  every write idempotent: a retried sync can never duplicate a task.
- **Pull** — the remote collection is merged in. A row that is newer remotely
  wins; a row with unpushed local changes always wins locally and goes up on
  the next pass. A fully-synced row that no longer exists remotely was deleted
  on another device, so it is removed here too.

Conflicts resolve last-write-wins on `updatedAt`, with local pending changes
taking precedence until they have been pushed.

Firestore's own offline cache is deliberately **disabled** — the app owns its
offline layer, and running both would create two competing sources of truth.

### What the user sees

| Badge         | Meaning                                             |
| ------------- | --------------------------------------------------- |
| **Synced**    | Device and server agree                             |
| **Syncing**   | A pass is running, or changes are queued            |
| **Offline**   | No connection; changes are safe on the device       |
| **Sync failed** | Last pass errored; tap Retry                      |
| **Local**     | No Firebase configured — intentionally local-only   |

Individual rows carry an amber dot while they are waiting to sync.

---

## Features

**Tasks** — create, edit, delete (with undo), complete/uncomplete, and a detail
view. Each task holds an id, title, description, priority, due date, completion
status, created date and last-updated date.

**Search & filter** — search by title, filter by All / Pending / Completed,
sort by due date, priority or recency. All of it runs in memory over the cached
list, so it costs nothing and works offline. Completed tasks always sink to the
bottom; undated tasks sort last.

**Startup** — a branded splash screen is on screen while local storage opens,
Firebase initialises and connectivity is probed, with a minimum visible time so
a warm start does not flash. Android's native launch window is themed to match
in both light and dark, so there is no white flash before Flutter takes over.

**UI** — Material 3, light and dark themes with a persisted preference,
skeleton loaders, distinct empty states for "no tasks yet" versus "nothing
matches your filters", inline error states with retry, colour-coded priority,
overdue highlighting, swipe-to-delete, and form validation with an
unsaved-changes guard.

---

## Tests

```bash
flutter test
```

31 tests covering JSON/Firestore serialization round trips, search / filter /
sort semantics, offline repository behaviour (including surviving a restart and
tombstoning deletes), and widget tests for the splash, task card and list
screen — including a guard that the sort control stays on screen at phone
width.

> Widget tests that touch Hive seed their data inside `tester.runAsync` — real
> disk I/O never completes under the fake clock `testWidgets` installs.

---

## Not implemented

Firebase Authentication and FCM notifications were listed as optional bonuses
and are not included; `firestore.rules` and the sync engine are both written so
that scoping tasks to a signed-in user is a contained change.
