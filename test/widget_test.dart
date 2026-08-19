import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';
import 'package:taskmanager/data/local/local_task_data_source.dart';
import 'package:taskmanager/data/models/task.dart';
import 'package:taskmanager/data/models/task_priority.dart';
import 'package:taskmanager/data/repositories/task_repository.dart';
import 'package:taskmanager/presentation/providers/settings_provider.dart';
import 'package:taskmanager/presentation/providers/task_provider.dart';
import 'package:taskmanager/app.dart';
import 'package:taskmanager/presentation/screens/task_list_screen.dart';
import 'package:taskmanager/presentation/widgets/task_card.dart';
import 'package:taskmanager/services/connectivity_service.dart';

Task sampleTask({
  String id = 'card-1',
  String title = 'Prepare the deck',
  bool isCompleted = false,
  bool isSynced = true,
}) {
  final now = DateTime(2026, 8, 10, 9);
  return Task(
    id: id,
    title: title,
    description: 'Slides for the review meeting',
    priority: TaskPriority.high,
    dueDate: DateTime(2026, 8, 12, 17),
    isCompleted: isCompleted,
    createdAt: now,
    updatedAt: now,
    isSynced: isSynced,
  );
}

void main() {
  group('TaskCard', () {
    testWidgets('renders title, description and priority', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TaskCard(
            task: sampleTask(),
            onTap: () {},
            onToggleCompleted: () {},
            onEdit: () {},
            onDelete: () {},
          ),
        ),
      ));

      expect(find.text('Prepare the deck'), findsOneWidget);
      expect(find.text('Slides for the review meeting'), findsOneWidget);
      expect(find.text('High'), findsOneWidget);
    });

    testWidgets('reports a completion toggle to its caller', (tester) async {
      var toggled = false;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TaskCard(
            task: sampleTask(),
            onTap: () {},
            onToggleCompleted: () => toggled = true,
            onEdit: () {},
            onDelete: () {},
          ),
        ),
      ));

      await tester.tap(find.byType(IconButton).first);
      await tester.pump();

      expect(toggled, isTrue);
    });

    testWidgets('shows the pending-sync dot only for unsynced tasks',
        (tester) async {
      Widget build(bool isSynced) => MaterialApp(
            home: Scaffold(
              body: TaskCard(
                task: sampleTask(isSynced: isSynced),
                onTap: () {},
                onToggleCompleted: () {},
                onEdit: () {},
                onDelete: () {},
              ),
            ),
          );

      await tester.pumpWidget(build(true));
      expect(find.byTooltip('Waiting to sync'), findsNothing);

      await tester.pumpWidget(build(false));
      expect(find.byTooltip('Waiting to sync'), findsOneWidget);
    });
  });

  group('SplashScreen', () {
    testWidgets('shows the brand, a caption and a progress indicator',
        (tester) async {
      await tester.pumpWidget(const SplashApp());
      // Past the entrance animation. Never pumpAndSettle here — the progress
      // indicator spins forever and would hang the test.
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Task Manager'), findsOneWidget);
      expect(find.text('Preparing your tasks…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('centres its content horizontally', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const SplashApp());
      await tester.pump(const Duration(milliseconds: 600));

      // Measured on the brand mark, not on text: the test font is far wider
      // than the real one, and a text-based assertion would have hidden the
      // Column shrink-wrapping to the left edge.
      const centre = 1080 / 3 / 2;
      expect(
        tester.getCenter(find.byIcon(Icons.checklist_rtl)).dx,
        moreOrLessEquals(centre, epsilon: 0.5),
      );
    });
  });

  group('TaskListScreen', () {
    late Directory directory;
    late LocalTaskDataSource local;
    late TaskRepository repository;
    late TaskProvider taskProvider;

    /// Seeds storage and boots the provider outside the fake-async zone —
    /// Hive performs real disk I/O, which never completes under `testWidgets`'
    /// fake clock unless it runs inside [WidgetTester.runAsync].
    Future<void> bootWith(
      WidgetTester tester,
      Future<void> Function(TaskRepository repository) seed,
    ) async {
      await tester.runAsync(() async {
        await seed(repository);
        await taskProvider.init();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: SettingsProvider(local)),
            ChangeNotifierProvider.value(value: taskProvider),
          ],
          child: const MaterialApp(home: TaskListScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('taskmanager_widget');
      local = LocalTaskDataSource();
      await local.init(directory: directory.path);
      repository = TaskRepository(
        local: local,
        connectivity: ConnectivityService(),
      );
      taskProvider = TaskProvider(
        repository: repository,
        connectivity: ConnectivityService(),
      );
    });

    tearDown(() async {
      taskProvider.dispose();
      await Hive.close();
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });

    testWidgets('shows the empty state when there are no tasks',
        (tester) async {
      await bootWith(tester, (_) async {});

      expect(find.text('No tasks yet'), findsOneWidget);
      expect(find.text('New task'), findsOneWidget);
    });

    testWidgets('lists stored tasks with their counters', (tester) async {
      await bootWith(tester, (repository) async {
        await repository.createTask(
          title: 'Book the venue',
          description: '',
          priority: TaskPriority.high,
        );
        await repository.createTask(
          title: 'Send invitations',
          description: '',
          priority: TaskPriority.low,
        );
      });

      expect(find.text('Book the venue'), findsOneWidget);
      expect(find.text('Send invitations'), findsOneWidget);
      expect(find.textContaining('2 pending'), findsOneWidget);
    });

    testWidgets('filters the list down to completed tasks', (tester) async {
      await bootWith(tester, (repository) async {
        final done = await repository.createTask(
          title: 'Finished chore',
          description: '',
          priority: TaskPriority.medium,
        );
        await repository.setCompletion(done, isCompleted: true);
        await repository.createTask(
          title: 'Open chore',
          description: '',
          priority: TaskPriority.medium,
        );
      });

      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();

      expect(find.text('Finished chore'), findsOneWidget);
      expect(find.text('Open chore'), findsNothing);
    });

    testWidgets('keeps the sort control on screen at phone width',
        (tester) async {
      // 1080x2400 @3x — the device the layout was reported broken on.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await bootWith(tester, (_) async {});

      // A horizontally scrolled-off widget is still in the tree, so assert on
      // where it actually paints rather than on mere presence.
      const logicalWidth = 1080 / 3;
      expect(
        tester.getRect(find.text('Due date')).right,
        lessThanOrEqualTo(logicalWidth),
      );
    });

    testWidgets('searching by title narrows the list locally', (tester) async {
      await bootWith(tester, (repository) async {
        await repository.createTask(
          title: 'Renew passport',
          description: '',
          priority: TaskPriority.medium,
        );
        await repository.createTask(
          title: 'Water the plants',
          description: '',
          priority: TaskPriority.medium,
        );
      });

      await tester.enterText(find.byType(TextField), 'passport');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Renew passport'), findsOneWidget);
      expect(find.text('Water the plants'), findsNothing);
    });
  });
}
