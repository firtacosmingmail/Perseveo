import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/analytics/analytics_events.dart';
import '../reminder_check_providers.dart';
import 'reminder_fix_guide.dart';
import 'reminder_test_card.dart';

/// Settings › "Check that reminders arrive" (`AppRoutes.reminderCheck`),
/// also the Today warning's "Fix it": what the week-2 re-check found (while
/// its warning is up), the reminder test and the fix guide.
class ReminderCheckScreen extends ConsumerWidget {
  const ReminderCheckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final recheck = ref.watch(reminderCheckProvider);
    final supported = ref.watch(reminderCheckSupportedProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!supported)
              const Text(
                'Reminders can be tested in the Perseveo app on your phone.',
                key: ValueKey('reminder-check-unsupported'),
              )
            else ...[
              if (recheck.showWarning)
                Card(
                  key: const ValueKey('reminder-check-issues'),
                  margin: const EdgeInsets.only(bottom: 16),
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'What we noticed',
                          style: theme.textTheme.titleMedium,
                        ),
                        for (final issue in recheck.issues)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('• ${reminderIssueMessage(issue)}'),
                          ),
                      ],
                    ),
                  ),
                ),
              Text(
                'Do your reminders arrive?',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: ReminderTestCard(
                    source: ReminderTestSource.settings,
                    embedGuide: false,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                "If reminders don't arrive",
                style: theme.textTheme.titleLarge,
              ),
              const ReminderFixGuide(),
            ],
          ],
        ),
      ),
    );
  }
}
