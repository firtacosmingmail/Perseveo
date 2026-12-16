import 'package:flutter/material.dart';

import '../../domain/goal_progress.dart';

/// A goal's progress toward its date on the goal screen: the countdown, "9
/// of 24 sessions done" with a bar, and the hours bank. Calm copy only: no
/// streaks, nothing that resets.
class GoalProgressCard extends StatelessWidget {
  final GoalProgress progress;
  final Color color;

  const GoalProgressCard({
    super.key,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final p = progress;
    return Card(
      key: ValueKey('goal-progress-${p.goal.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flag_rounded, size: 20, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.goal.isDone ? 'Done' : p.countdown,
                    key: const ValueKey('goal-progress-countdown'),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              p.sessions.text,
              key: const ValueKey('goal-progress-sessions'),
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 6),
            ProgressLineBar(fraction: p.sessions.fraction, color: color),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.hourglass_bottom_rounded, size: 18, color: muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.hoursText,
                    key: const ValueKey('goal-progress-hours'),
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One goal on the Today tab: its title and countdown, then a thin bar with
/// "9 of 24 sessions done · 31 hours so far". Tap: the goal screen.
class TodayGoalProgressTile extends StatelessWidget {
  final GoalProgress progress;
  final Color color;
  final VoidCallback? onTap;

  const TodayGoalProgressTile({
    super.key,
    required this.progress,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final p = progress;
    final details = [
      p.sessions.text,
      if (p.invested > Duration.zero) '${formatHoursBank(p.invested)} so far',
    ].join(' · ');
    return Card(
      key: ValueKey('today-goal-progress-${p.goal.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.flag_rounded, size: 18, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      p.goal.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    p.countdown,
                    key: ValueKey('today-countdown-${p.goal.id}'),
                    style: theme.textTheme.labelLarge?.copyWith(color: color),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ProgressLineBar(fraction: p.sessions.fraction, color: color),
              const SizedBox(height: 6),
              Text(
                details,
                key: ValueKey('today-progress-line-${p.goal.id}'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The thin bar under the "N of M sessions done" line.
class ProgressLineBar extends StatelessWidget {
  final double fraction;
  final Color color;

  const ProgressLineBar({
    super.key,
    required this.fraction,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: LinearProgressIndicator(
      value: fraction.clamp(0.0, 1.0),
      minHeight: 6,
      color: color,
      backgroundColor: color.withValues(alpha: 0.15),
    ),
  );
}
