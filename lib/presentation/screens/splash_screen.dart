import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Branded first screen, shown while `AppDependencies` are being built.
///
/// It renders without any provider in scope, because it is on screen *before*
/// the dependency graph exists.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  /// Minimum time the splash stays up, even when startup finishes sooner.
  /// Without it, a warm start flashes the screen for a few frames, which reads
  /// as a glitch rather than as a launch screen.
  static const Duration minimumVisible = Duration(milliseconds: 1100);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, (1 - value) * 16),
              child: child,
            ),
          ),
          // The Scaffold body hands down *loose* horizontal constraints, so a
          // bare Column would shrink-wrap to its widest child and sit against
          // the left edge — leaving its "centred" children off-centre. Pinning
          // the width is what actually centres the screen.
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                const Spacer(flex: 3),
                const _BrandMark(),
                const SizedBox(height: 28),
                Text(
                  'Task Manager',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your tasks, online or off',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(flex: 4),
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor: AlwaysStoppedAnimation(scheme.primary),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Preparing your tasks…',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 44),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.28),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Icon(Icons.checklist_rtl, size: 42, color: scheme.onPrimary),
    );
  }
}
