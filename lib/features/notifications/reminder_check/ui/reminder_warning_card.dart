import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../reminder_check_providers.dart';
import 'reminder_fix_guide.dart';

/// Today's warning from the week-2 reminder re-check: only while it found
/// something (`RecheckState.showWarning`). "Fix it" opens the check screen;
/// the close button dismisses it (checked once more a few days later).
class ReminderWarningCard extends ConsumerWidget {
  const ReminderWarningCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(reminderCheckProvider);
    if (!state.showWarning || state.issues.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        key: const ValueKey('today-reminder-warning'),
        margin: EdgeInsets.zero,
        color: scheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Icon(
                  Icons.notifications_paused_rounded,
                  color: scheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Text(
                      'Reminders may not be reaching you',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reminderIssueMessage(state.issues.first),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('today-reminder-warning-fix'),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => context.push(AppRoutes.reminderCheck),
                      child: const Text('Fix it'),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('today-reminder-warning-dismiss'),
                tooltip: 'Dismiss',
                icon: const Icon(Icons.close_rounded),
                color: scheme.onSecondaryContainer,
                onPressed: () =>
                    ref.read(reminderCheckProvider.notifier).dismiss(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
