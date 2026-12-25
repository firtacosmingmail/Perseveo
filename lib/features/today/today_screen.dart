import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/feature_flags.dart';
import '../../core/router/app_routes.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/message_view.dart';
import '../../data/models/completion_log.dart';
import '../../data/models/habit.dart';
import '../../domain/providers.dart';
import '../ads/ad_placement.dart';
import '../ads/ad_slot.dart';
import '../focus/focus_providers.dart';
import '../goal_habits/goal_habits.dart';
import '../goal_habits/goal_habits_providers.dart';
import '../habits/widgets/habit_card.dart';
import '../habits/widgets/schedule_summary.dart';
import '../notifications/reminder_check/ui/reminder_warning_card.dart';
import '../projects/models/projects_data.dart';
import '../projects/models/session.dart';
import '../projects/projects_providers.dart';
import '../projects/ui/widgets/goal_progress_card.dart';
import '../projects/ui/widgets/project_widgets.dart';
import '../quotes/widgets/today_quote_card.dart';
import '../sync/ui/sync_status_indicator.dart';
import 'today.dart';

/// "Good morning", "Good afternoon" or "Good evening".
String greetingFor(DateTime now) {
  if (now.hour < 12) return 'Good morning ☀️';
  if (now.hour < 18) return 'Good afternoon 🌤️';
  return 'Good evening 🌙';
}

/// Today tab (`/today`), the app's home:
/// * the reminder warning of the week-2 re-check, only when it found a
///   problem ([ReminderWarningCard]);
/// * today's quote ([TodayQuoteCard]; nothing when there is none);
/// * the next block, with its "Start focus" button on the day;
/// * "Toward the date": the active goals' countdowns ("37 days left"),
///   sessions done of needed and hours so far (at most
///   [todayMaxGoalProgress], soonest date first; tap: the goal screen);
/// * the plan tasks due today (and overdue ones) of the active goals;
/// * today's habits of the active goals, then the "Not linked to a goal"
///   ones, with their check-in buttons; the "+" next to the Habits title
///   opens the new-habit form, "All habits" opens the full list.
///
/// Free accounts see the Habits-list inline ad between the habit cards
/// (same placement and rule as the old Habits tab, [habitsListAdAfter]).
/// At most this many goals are shown in "Toward the date".
const todayMaxGoalProgress = 3;

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueTodayProvider);
    final log = ref.watch(completionsProvider);
    final projects = ref.watch(projectsDataProvider);

    final error = due.error ?? log.error ?? projects.error;
    final Widget body;
    if (error != null) {
      body = MessageView(
        emoji: '😵',
        title: 'Something went wrong',
        message: 'Today could not be loaded.\n$error',
      );
    } else if (!due.hasValue || !log.hasValue || !projects.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = _TodayList(
        due: due.requireValue,
        log: log.requireValue,
        data: projects.requireValue,
      );
    }
    return Scaffold(body: SafeArea(bottom: false, child: body));
  }
}

class _TodayList extends ConsumerWidget {
  final List<Habit> due;
  final CompletionLog log;
  final ProjectsData data;

  const _TodayList({required this.due, required this.log, required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockProvider)();
    final flags = ref.watch(featureFlagsProvider);
    // Rebuild when a focus session starts or ends (the next block skips
    // the block sessions already focused on).
    ref.watch(activeFocusSessionProvider);
    final focus = flags.focusTimer ? ref.read(focusServiceProvider) : null;
    final next = nextBlockSession(
      data,
      now: now,
      hasFocusSession: focus?.hasFocusSession,
    );
    final goalProgress = ref
        .watch(countdownProgressProvider)
        .take(todayMaxGoalProgress)
        .toList();
    final tasks = tasksDueToday(data, today);
    final habits = todayHabits(due, data);
    final done = habits.where((h) => log.isCompleted(h.id, today)).length;

    // Habits of the active goals, "Not linked to a goal" last; without
    // any linked habit, one plain list.
    final groups = ref.watch(goalHabitsEnabledProvider)
        ? groupHabitsByGoal(habits, data)
        : [HabitGoalGroup(habits: habits)];
    final grouped = groups.any((g) => !g.isUnlinked);
    var position = 0;
    List<Widget> tile(Habit h) {
      position++;
      return [
        _TodayHabitTile(habit: h, log: log),
        if (habitsListAdAfter(position, habits.length))
          AdSlot(
            key: ValueKey('today-ad-$position'),
            placement: AdPlacement.habitsList,
          ),
      ];
    }

    return ListView(
      key: const ValueKey('today-list'),
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        _Header(greeting: greetingFor(now)),
        // The week-2 reminder re-check found a problem (dismissible).
        const ReminderWarningCard(),
        const TodayQuoteCard(),
        const _SectionTitle('Next block'),
        _NextBlockCard(
          session: next,
          data: data,
          today: today,
          showFocus: flags.focusTimer,
        ),
        if (goalProgress.isNotEmpty) ...[
          const _SectionTitle('Toward the date'),
          for (final p in goalProgress)
            TodayGoalProgressTile(
              progress: p,
              color: projectColor(p.goal.projectId),
              onTap: () => context.push(
                AppRoutes.goalEditor(
                  p.goal.projectId,
                  p.goal.id,
                  from: AppRoutes.goalFromToday,
                ),
              ),
            ),
        ],
        if (tasks.isNotEmpty) ...[
          const _SectionTitle('Tasks due'),
          for (final t in tasks) _TaskTile(item: t, today: today),
        ],
        _SectionTitle(
          'Habits',
          action: IconButton.filledTonal(
            key: const ValueKey('today-new-habit'),
            iconSize: 20,
            // A small 36 dp circle inside a full 48 dp tap target.
            style: IconButton.styleFrom(
              fixedSize: const Size.square(36),
              minimumSize: const Size.square(36),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            onPressed: () => context.push(AppRoutes.newHabit),
            // The screen reader label (a tooltip would be read twice).
            icon: const Icon(Icons.add_rounded, semanticLabel: 'New habit'),
          ),
          trailing: habits.isEmpty
              ? null
              : Text(
                  '$done/${habits.length} done',
                  key: const ValueKey('today-progress'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
        ),
        if (habits.isEmpty)
          const _Note('No habits due today.')
        else
          for (final g in groups) ...[
            if (grouped) _GoalGroupLabel(group: g),
            for (final h in g.habits) ...tile(h),
          ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const ValueKey('today-all-habits'),
              onPressed: () => context.push(AppRoutes.habits),
              icon: const Icon(Icons.list_rounded),
              label: const Text('All habits'),
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final String greeting;

  const _Header({required this.greeting});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(greeting, style: theme.textTheme.headlineMedium),
          ),
          const SyncStatusIndicator(),
          IconButton(
            key: const ValueKey('profile-button'),
            tooltip: 'Profile',
            onPressed: () => context.push(AppRoutes.profile),
            icon: const Icon(Icons.account_circle_rounded),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  /// A compact button right next to the title (e.g. the Habits "+").
  final Widget? action;

  /// Right-aligned (e.g. the habits' "2/3 done").
  final Widget? trailing;

  const _SectionTitle(this.text, {this.action, this.trailing});

  @override
  Widget build(BuildContext context) {
    final title = Text(text, style: Theme.of(context).textTheme.titleLarge);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, action == null ? 20 : 12, 20, 6),
      child: Row(
        children: [
          if (action == null)
            Expanded(child: title)
          else ...[
            Flexible(child: title),
            const SizedBox(width: 4),
            action!,
            const Spacer(),
          ],
          ?trailing,
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;

  const _Note(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Text(
        text,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// The next block: its project, day and time, and "Start focus" on the
/// day. Without one, a way to plan blocks (or to set up a first goal).
class _NextBlockCard extends StatelessWidget {
  final Session? session;
  final ProjectsData data;
  final DateTime today;
  final bool showFocus;

  const _NextBlockCard({
    required this.session,
    required this.data,
    required this.today,
    required this.showFocus,
  });

  @override
  Widget build(BuildContext context) {
    final s = session;
    if (s == null) {
      final noProjects = data.projects.every((p) => p.archived);
      return Card(
        key: const ValueKey('today-no-block'),
        child: ListTile(
          leading: const Icon(Icons.event_available_rounded),
          title: Text(
            noProjects ? 'No goal yet' : 'No block planned this week',
          ),
          subtitle: Text(
            noProjects
                ? 'Set up a goal and book time to work on it.'
                : 'Book a time block on one of your goals.',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.go(AppRoutes.projects),
        ),
      );
    }
    final project = data.project(s.projectId)!;
    final label = s.label?.trim();
    final title = label == null || label.isEmpty
        ? project.name
        : '$label · ${project.name}';
    return SessionTile(
      key: ValueKey('today-next-block-${s.key}'),
      session: s,
      title: title,
      color: projectColor(project.id),
      canAttend: !s.date.isAfter(today),
      showFocus: showFocus && isSameDay(s.date, today),
    );
  }
}

/// A plan task due: tick it off, or open its goal.
class _TaskTile extends ConsumerWidget {
  final TodayTask item;
  final DateTime today;

  const _TaskTile({required this.item, required this.today});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final t = item.task;
    final overdue = item.isOverdue(today);
    return Card(
      key: ValueKey('today-task-${t.id}'),
      child: ListTile(
        leading: Checkbox(
          key: ValueKey('today-task-done-${t.id}'),
          value: t.done,
          onChanged: (v) => ref
              .read(projectServiceProvider)
              .setPlanTaskDone(t.id, v ?? false),
        ),
        title: Text(t.title),
        subtitle: Text(
          [
            item.goal.title,
            if (overdue) 'due ${shortDate(t.deliveryDate!)}',
          ].join(' · '),
          style: overdue
              ? theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                )
              : null,
        ),
        onTap: () => context.push(
          AppRoutes.goalEditor(item.project.id, item.goal.id),
        ),
      ),
    );
  }
}

/// A goal's name (or "Not linked to a goal") above its habits.
class _GoalGroupLabel extends StatelessWidget {
  final HabitGoalGroup group;

  const _GoalGroupLabel({required this.group});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final project = group.project?.name;
    return Padding(
      key: ValueKey('today-habit-group-${group.goal?.id ?? 'none'}'),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
      child: Row(
        children: [
          Icon(
            group.isUnlinked ? Icons.link_off_rounded : Icons.flag_rounded,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              [group.title, ?project].join(' · '),
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayHabitTile extends ConsumerWidget {
  final Habit habit;
  final CompletionLog log;

  const _TodayHabitTile({required this.habit, required this.log});

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    try {
      await ref
          .read(habitServiceProvider)
          .toggleCompletion(habit.id, ref.read(todayProvider));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text('Could not check in: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return HabitCard(
      key: ValueKey('habit-card-${habit.id}'),
      habit: habit,
      streak: ref.watch(streakProvider(habit.id)),
      completed: log.isCompleted(habit.id, today),
      weekProgress: weeklyProgress(habit, log, today),
      showCheckIn: true,
      checkInKey: ValueKey('checkin-${habit.id}'),
      onCheckIn: () => _toggle(context, ref),
      onTap: () => context.push(AppRoutes.habitDetails(habit.id)),
    );
  }
}
