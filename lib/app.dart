import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'bootstrap.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/task_repository.dart';
import 'presentation/providers/settings_provider.dart';
import 'presentation/providers/task_provider.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/screens/task_list_screen.dart';
import 'services/connectivity_service.dart';

/// Startup shell: shows [SplashScreen] while the dependency graph is built,
/// then swaps in the real app — or [BootstrapFailureApp] if local storage
/// could not be opened.
class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  late Future<AppDependencies> _bootstrap = _start();

  Future<AppDependencies> _start() async {
    final startedAt = DateTime.now();
    final dependencies = await AppDependencies.create();

    final remaining =
        SplashScreen.minimumVisible - DateTime.now().difference(startedAt);
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }
    return dependencies;
  }

  void _retry() => setState(() => _bootstrap = _start());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppDependencies>(
      future: _bootstrap,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return BootstrapFailureApp(
            message: 'Local storage could not be opened.\n${snapshot.error}',
            onRetry: _retry,
          );
        }

        final dependencies = snapshot.data;
        if (dependencies == null) return const SplashApp();

        return MultiProvider(
          providers: [
            Provider<ConnectivityService>.value(
              value: dependencies.connectivity,
            ),
            Provider<TaskRepository>.value(value: dependencies.repository),
            ChangeNotifierProvider(
              create: (_) => SettingsProvider(dependencies.local),
            ),
            ChangeNotifierProvider(
              create: (_) => TaskProvider(
                repository: dependencies.repository,
                connectivity: dependencies.connectivity,
              )..init(),
            ),
          ],
          child: const TaskManagerApp(),
        );
      },
    );
  }
}

/// The splash screen's own [MaterialApp]. It cannot reuse [TaskManagerApp]
/// because the stored theme preference lives in local storage, which is
/// exactly what is still being opened — so it follows the system theme.
class SplashApp extends StatelessWidget {
  const SplashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const SplashScreen(),
    );
  }
}

/// Root widget. Every dependency is injected above it in [main], so this stays
/// a thin shell around theming and the home route.
class TaskManagerApp extends StatelessWidget {
  const TaskManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<SettingsProvider, ThemeMode>(
      (settings) => settings.themeMode,
    );

    return MaterialApp(
      title: 'Task Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const TaskListScreen(),
    );
  }
}

/// Shown when local storage itself could not be opened — without it there is
/// no source of truth to render, so the app offers a retry instead of a blank
/// screen.
class BootstrapFailureApp extends StatelessWidget {
  const BootstrapFailureApp({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.warning_amber_rounded, size: 48),
                const SizedBox(height: 18),
                Text(
                  'Task Manager could not start',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
