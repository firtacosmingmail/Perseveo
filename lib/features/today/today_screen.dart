import 'dart:async';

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
import '../notifications/inbox/ui/notifications_screen.dart'
    show NotificationBell;
import '../notifications/reminder_check/ui/reminder_warning_card.dart';
import '../plus/week_three_offer.dart';
import '../projects/models/projects_data.dart';
import '../projects/models/session.dart';
import '../projects/projects_providers.dart';
import '../projects/ui/widgets/goal_progress_card.dart';
import '../projects/ui/widgets/project_widgets.dart';
import '../quotes/widgets/today_quote_card.dart';
import '../sync/ui/sync_status_indicator.dart';
import 'overlap_warning.dart';
import 'today.dart';

/// "Good morning", "Good afternoon" or "Good evening".
String greetingFor(DateTime now) {
  if (now.hour < 12) return 'Good morning ☀️';
  if (now.hour < 18) return 'Good afternoon 🌤️';
  return 'Good evening 🌙';
}

/// Today tab (`/today`), the app's home:
/// * the header: greeting, sync status, the notifications bell (a dot when
///   something is unread; opens `/notifications`) and Profile;
/// * the reminder warning of the week-2 re-check, only when it found a
///   problem ([ReminderWarningCard]);
/// * the overlap warning while sessions overlap ([OverlapWarningCard]);
/// * today's quote ([TodayQuoteCard]; nothing when there is none);
/// * "What to do now": the session taking place now with its time left
///   and "Start focus", or a calm rest note;
/// * "Next block": the session after it today (no "Start focus" until it
///   starts), or a calm note when nothing else is planned today;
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
    return Scaffold(
      // The one-time Plus offer after three weeks of kept blocks.
      body: WeekThreeOfferHost(child: SafeArea(bottom: false, child: body)),
    );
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
        // Sessions overlap today or in the coming days (dismissible).
        const OverlapWarningCard(),
        const TodayQuoteCard(),
        _NowAndNextSections(data: data),
        if (goalProgress.isNotEmpty) ...[
          const _SectionTitle('Toward the date'),
          for (final p in goalProgress)
            TodayGoalProgressTile(
              progress: p,
              color: projectColorIn(data, p.goal.projectId),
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
          // The notifications list, with a dot when something is unread.
          const NotificationBell(),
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

/// "Label · Project" (or the project's name alone).
String _sessionTitle(Session s, ProjectsData data) {
  final name = data.project(s.projectId)?.name ?? 'Project';
  final label = s.label?.trim();
  return label == null || label.isEmpty ? name : '$label · $name';
}

/// "What to do now" then "Next block" ([nowAndNextSessions]). Re-checked
/// every minute so the time left and the sections follow the clock.
class _NowAndNextSections extends ConsumerStatefulWidget {
  final ProjectsData data;

  const _NowAndNextSections({required this.data});

  @override
  ConsumerState<_NowAndNextSections> createState() =>
      _NowAndNextSectionsState();
}

class _NowAndNextSectionsState extends ConsumerState<_NowAndNextSections> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final now = ref.read(clockProvider)();
    final flags = ref.watch(featureFlagsProvider);
    // Rebuild when a focus session starts or ends: "now" follows the
    // running timer, "next" skips sessions already focused on.
    final active = ref.watch(activeFocusSessionProvider).value;
    final focus = flags.focusTimer ? ref.read(focusServiceProvider) : null;
    final picked = nowAndNextSessions(
      data,
      now: now,
      hasFocusSession: focus?.hasFocusSession,
      focusKey: active == null
          ? null
          : '${active.timeBlockId}|${dateKey(active.date)}',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('What to do now'),
        _NowCard(
          session: picked.current,
          data: data,
          now: now,
          showFocus: flags.focusTimer,
        ),
        const _SectionTitle('Next block'),
        _NextBlockCard(
          session: picked.next,
          data: data,
          now: now,
          hasFocusSession: focus?.hasFocusSession,
        ),
      ],
    );
  }
}

/// The session taking place now: project colour, label, time left and
/// "Start focus" (or "Focus running"). Nothing now: a calm rest note.
class _NowCard extends StatelessWidget {
  final Session? session;
  final ProjectsData data;
  final DateTime now;
  final bool showFocus;

  const _NowCard({
    required this.session,
    required this.data,
    required this.now,
    required this.showFocus,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = session;
    if (s == null) {
      return const _RestCard(
        key: ValueKey('today-now-rest'),
        icon: Icons.self_improvement_rounded,
        title: 'Nothing scheduled right now. Take a breather.',
      );
    }
    final color = projectColorIn(data, s.projectId);
    return Card(
      key: ValueKey('today-now-${s.key}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 6,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _sessionTitle(s, data),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${s.startTime}–${s.endTime} · ${timeLeftLabel(s, now)}',
                      key: const ValueKey('today-now-time-left'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (showFocus) StartFocusButton(session: s),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The next block today (no "Start focus": it has not started). Nothing
/// else today: a calm note, with the next block of the coming days if any;
/// without any goal, a way to set one up.
class _NextBlockCard extends StatelessWidget {
  final Session? session;
  final ProjectsData data;
  final DateTime now;
  final bool Function(String timeBlockId, DateTime date)? hasFocusSession;

  const _NextBlockCard({
    required this.session,
    required this.data,
    required this.now,
    required this.hasFocusSession,
  });

  @override
  Widget build(BuildContext context) {
    final s = session;
    if (s != null) {
      return SessionTile(
        key: ValueKey('today-next-block-${s.key}'),
        session: s,
        title: _sessionTitle(s, data),
        color: projectColorIn(data, s.projectId),
        canAttend: true,
      );
    }
    final noProjects = data.projects.every((p) => p.archived);
    if (noProjects) {
      return Card(
        key: const ValueKey('today-no-block'),
        child: ListTile(
          leading: const Icon(Icons.event_available_rounded),
          title: const Text('No goal yet'),
          subtitle: const Text('Set up a goal and book time to work on it.'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.go(AppRoutes.projects),
        ),
      );
    }
    // The first block of the coming days, as a gentle pointer.
    final upcoming = nextBlockSession(
      data,
      now: addDays(dateOnly(now), 1),
      hasFocusSession: hasFocusSession,
    );
    return _RestCard(
      key: const ValueKey('today-next-rest'),
      icon: Icons.nightlight_round,
      title: "That's it for today. Rest well.",
      subtitle: upcoming == null
          ? null
          : 'Next up: ${shortDate(upcoming.date)} · '
                '${upcoming.startTime} · ${_sessionTitle(upcoming, data)}',
    );
  }
}

/// A quiet card for the times with nothing to do.
class _RestCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const _RestCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      child: ListTile(
        leading: Icon(icon, color: muted),
        title: Text(title, style: theme.textTheme.bodyLarge),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, style: TextStyle(color: muted)),
      ),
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
        onTap: () =>
            context.push(AppRoutes.goalEditor(item.project.id, item.goal.id)),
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
