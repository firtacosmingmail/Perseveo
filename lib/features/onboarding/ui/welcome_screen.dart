import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_providers.dart';
import '../../../core/config/feature_flags.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/message_view.dart';
import '../../../domain/providers.dart';
import '../../notifications/reminder_check/reminder_check_providers.dart';
import '../../notifications/reminder_check/ui/reminder_test_card.dart';
import '../../projects/domain/overlap.dart';
import '../../projects/notifications/project_notifications_providers.dart';
import '../../projects/models/clock_time.dart';
import '../../projects/models/time_block.dart';
import '../../projects/projects_providers.dart';
import '../../projects/ui/widgets/project_color_picker.dart';
import '../../projects/ui/widgets/project_widgets.dart';
import '../domain/block_proposal.dart';
import '../domain/onboarding_options.dart';
import '../models/onboarding_draft.dart';
import '../onboarding_providers.dart';

/// The onboarding wizard (`/welcome`, docs/PROJECTS.md "Onboarding"):
/// seven short steps that end with one project, one goal, its first tasks
/// and a booked first week. Behind `FeatureFlags.onboarding`.
///
/// Opened on its own after sign-in for an account without projects
/// (`OnboardingGate`), and from "New project" ([fromNewProject]). Every answer
/// is saved in the [onboardingDraftProvider] as it changes; nothing is
/// written to the projects data until the last step, then everything is
/// written in one `ProjectService.createPlanFromWizard` call.
class WelcomeScreen extends ConsumerStatefulWidget {
  /// Opened from "New project" (closing returns there) rather than on its
  /// own after sign-in (closing goes to the app).
  final bool fromNewProject;

  const WelcomeScreen({super.key, this.fromNewProject = false});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

enum _Permission { notAsked, granted, denied }

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  late final TextEditingController _title;
  late final TextEditingController _projectName;
  late final TextEditingController _note;
  final List<TextEditingController> _taskControllers = [];
  List<String>? _tasksShown;

  bool _forward = true;
  bool _saving = false;
  bool _leaving = false;
  String? _error;
  _Permission _permission = _Permission.notAsked;

  /// The reminder test was answered "I got it" or skipped (or reminders
  /// were declined): the last step may finish.
  bool _reminderCheckDone = false;

  /// The mobile apps test reminders before setup can finish.
  bool get _reminderCheckSupported => ref.read(reminderCheckSupportedProvider);

  OnboardingDraft get _draft => ref.read(onboardingDraftProvider);

  Future<void> _update(OnboardingDraft Function(OnboardingDraft) change) =>
      ref.read(onboardingDraftProvider.notifier).update(change);

  @override
  void initState() {
    super.initState();
    final d = _draft;
    _title = TextEditingController(text: d.goalTitle);
    _projectName = TextEditingController(text: d.projectName);
    _note = TextEditingController(text: d.obstacleNote);
  }

  @override
  void dispose() {
    _title.dispose();
    _projectName.dispose();
    _note.dispose();
    for (final c in _taskControllers) {
      c.dispose();
    }
    super.dispose();
  }

  /// Keeps one controller per task in sync with the draft's tasks (only
  /// rebuilt when the list was replaced, not on each keystroke).
  void _syncTaskControllers(List<String> tasks) {
    if (identical(tasks, _tasksShown)) return;
    final same = _tasksShown != null &&
        _tasksShown!.length == tasks.length &&
        _taskControllers.length == tasks.length &&
        [for (final c in _taskControllers) c.text].join('\n') ==
            tasks.join('\n');
    _tasksShown = tasks;
    if (same) return;
    for (final c in _taskControllers) {
      c.dispose();
    }
    _taskControllers
      ..clear()
      ..addAll([for (final t in tasks) TextEditingController(text: t)]);
  }

  // Validation ---------------------------------------------------------------

  BlockProposal _proposal(OnboardingDraft d) {
    final start = d.effectiveStart;
    final end = d.effectiveEnd;
    if (start == null || end == null || d.weekdays.isEmpty) {
      return BlockProposal.empty;
    }
    return proposeBlocks(
      weekdays: d.weekdays,
      start: start,
      end: end,
      data: ref.read(projectServiceProvider).data,
      today: ref.read(todayProvider),
    );
  }

  /// Opens the 24-hour time picker on [initial].
  Future<ClockTime?> _pickTime(ClockTime initial, String help) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
      helpText: help,
      // The wizard shows times as 24-hour "19:00".
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return null;
    return ClockTime(picked.hour, picked.minute);
  }

  /// The picked time becomes the start, and the part of the day follows
  /// it. A custom end time is kept (it is checked against the new start).
  Future<void> _pickStart() async {
    final current = _draft.effectiveStart ?? PartOfDay.evening.preferred;
    final t = await _pickTime(current, 'Start time');
    if (t == null) return;
    await _update(
      (x) => x.copyWith(
        startTime: () => t,
        partOfDay: () => PartOfDay.containing(t),
      ),
    );
  }

  /// The picked time becomes the end (the length chips then show the
  /// matching length, if any, as selected).
  Future<void> _pickEnd() async {
    final d = _draft;
    final start = d.effectiveStart ?? PartOfDay.evening.preferred;
    final current = d.effectiveEnd ??
        d.endTime ??
        ClockTime(
          ((start.minutesOfDay + d.sessionMinutes) ~/ 60).clamp(0, 23),
          (start.minutesOfDay + d.sessionMinutes) % 60,
        );
    final t = await _pickTime(current, 'End time');
    if (t == null) return;
    await _update(
      (x) => x.copyWith(
        endTime: () => t,
        // Picking an end before any start: start at the evening preset.
        partOfDay: () => x.partOfDay ?? PartOfDay.containing(start),
      ),
    );
  }

  bool _stepValid(OnboardingDraft d) {
    final today = ref.read(todayProvider);
    return switch (d.step) {
      0 => d.goalTitle.trim().isNotEmpty,
      1 => d.deadline != null && !d.deadline!.isBefore(today),
      2 || 3 => true,
      // Overlaps only warn: they never block Next.
      4 => !_proposal(d).isEmpty,
      // Empty steps are simply not created (none at all is fine).
      5 => true,
      _ => !_saving && (_reminderCheckDone || !_reminderCheckSupported),
    };
  }

  // Navigation ---------------------------------------------------------------

  Future<void> _next() async {
    final d = _draft;
    if (!_stepValid(d)) return;
    if (d.step == OnboardingDraft.lastStep) return _finish();
    var next = d.copyWith(step: d.step + 1);
    // Untouched steps are (re)set to empty fields; this also clears the
    // pre-filled examples of drafts saved by older versions.
    if (next.step == 5 && (next.tasks == null || !next.tasksEdited)) {
      // Empty fields; the starter tasks are their hints.
      next = next.copyWith(
        tasks: () => List.filled(starterTasksFor(next.goalType).length, ''),
        tasksGoalType: () => next.goalType,
        tasksEdited: false,
      );
    }
    setState(() {
      _forward = true;
      _error = null;
    });
    FocusScope.of(context).unfocus();
    await _update((_) => next);
  }

  Future<void> _back() async {
    final d = _draft;
    if (d.step == 0) return _leave();
    setState(() {
      _forward = false;
      _error = null;
    });
    FocusScope.of(context).unfocus();
    await _update((x) => x.copyWith(step: x.step - 1));
  }

  Future<void> _leave() async {
    final ok = await confirmDialog(
      context,
      title: 'Finish this later?',
      message:
          'Your answers are kept on this device. You can pick up where you '
          'left off from Projects › New project.',
      confirmLabel: 'Leave for now',
      destructive: false,
    );
    if (!ok || !mounted) return;
    setState(() => _leaving = true);
    if (widget.fromNewProject && context.canPop()) {
      context.pop();
    } else {
      ref.read(onboardingDismissedProvider.notifier).dismiss();
      context.go(AppRoutes.projects);
    }
  }

  Future<void> _finish() async {
    final d = _draft;
    setState(() {
      _saving = true;
      _error = null;
    });
    final proposal = _proposal(d);
    try {
      final result = await ref
          .read(projectServiceProvider)
          .createPlanFromWizard(
            projectName: d.effectiveProjectName,
            goalTitle: d.goalTitle,
            deadline: d.deadline!,
            planTasks: [
              for (final t in d.tasks ?? const <String>[])
                if (t.trim().isNotEmpty) t.trim(),
            ],
            timeBlocks: [
              for (final b in proposal.blocks)
                (start: b.start, end: b.end, weekdays: b.weekdays),
            ],
            // Step 5 warned about any overlap; the user chose to keep it.
            allowOverlaps: true,
            goalType: d.goalType,
            obstacles: d.obstacles,
            obstacleNote: d.obstacleNote,
            helps: d.helps,
            colorValue: d.projectColor,
          );
      await ref.read(onboardingDraftProvider.notifier).complete();
      // Reminders are on: the week-2 re-check counts from now.
      if (_permission == _Permission.granted && _reminderCheckSupported) {
        await ref.read(reminderCheckProvider.notifier).markSetup();
      }
      ref.read(analyticsProvider)
        ..projectCreated(CreationSource.onboarding)
        ..goalCreated(
          CreationSource.onboarding,
          planTasks: (d.tasks ?? const <String>[])
              .where((t) => t.trim().isNotEmpty)
              .length,
        )
        ..onboardingCompleted(timeBlocks: result.timeBlocks.length);
      if (!mounted) return;
      setState(() => _leaving = true);
      context.go(AppRoutes.projectDetails(result.project.id));
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '${e.message}';
      });
    }
  }

  Future<void> _askPermission() async {
    final granted = await ref
        .read(projectNotificationSchedulerProvider)
        .requestPermission();
    await ref.read(onboardingStoreProvider).markPermissionHandled();
    if (!mounted) return;
    setState(
      () => _permission = granted ? _Permission.granted : _Permission.denied,
    );
  }

  /// "Not now": no reminders, so the reminder test is skipped too.
  Future<void> _declinePermission() async {
    await ref.read(onboardingStoreProvider).markPermissionHandled();
    if (_reminderCheckSupported) {
      await ref
          .read(reminderCheckProvider.notifier)
          .recordTest(ReminderTestResult.skipped, ReminderTestSource.setup);
    }
    if (!mounted) return;
    setState(() {
      _permission = _Permission.denied;
      _reminderCheckDone = true;
    });
  }

  // Build --------------------------------------------------------------------

  static const _titles = [
    'Your goal',
    'Deadline',
    'What gets in the way',
    'What helps',
    'Your time',
    'First steps',
    'Your first week',
  ];

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(featureFlagsProvider).onboarding) {
      return Scaffold(
        appBar: AppBar(),
        body: const MessageView(
          key: ValueKey('welcome-disabled'),
          emoji: '🚧',
          title: 'Not available yet',
          message: 'The guided setup is coming soon.',
        ),
      );
    }
    final d = ref.watch(onboardingDraftProvider);
    // Rebuild the proposal when the other blocks change.
    ref.watch(projectsDataProvider);
    final stepKey = ValueKey('welcome-step-${d.step}');
    final scheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: _leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            key: const ValueKey('welcome-close'),
            tooltip: 'Finish later',
            icon: const Icon(Icons.close_rounded),
            onPressed: _leave,
          ),
          title: Text(_titles[d.step]),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        key: const ValueKey('welcome-progress'),
                        value: (d.step + 1) / (OnboardingDraft.lastStep + 1),
                        minHeight: 6,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [...previous, ?current],
                      ),
                      transitionBuilder: (child, animation) {
                        final incoming = child.key == stepKey;
                        final dx = (_forward ? 1.0 : -1.0) * 0.15;
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween(
                              begin: Offset(incoming ? dx : -dx, 0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: KeyedSubtree(key: stepKey, child: _step(d)),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: OverlapMessageCard(
                        key: const ValueKey('welcome-error'),
                        title: 'Could not create your plan',
                        message: _error!,
                      ),
                    ),
                  _BottomBar(
                    step: d.step,
                    canGoNext: _stepValid(d) && !_saving,
                    nextLabel: (d.step == 2 && d.obstacles.isEmpty &&
                                d.obstacleNote.trim().isEmpty) ||
                            (d.step == 3 && d.helps.isEmpty) ||
                            (d.step == 5 &&
                                !(d.tasks ?? const <String>[])
                                    .any((t) => t.trim().isNotEmpty))
                        ? 'Skip'
                        : 'Next',
                    saving: _saving,
                    onBack: _back,
                    onNext: _next,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(OnboardingDraft d) => switch (d.step) {
    0 => _goalStep(d),
    1 => _deadlineStep(d),
    2 => _obstaclesStep(d),
    3 => _helpsStep(d),
    4 => _timeStep(d),
    5 => _tasksStep(d),
    _ => _firstWeekStep(d),
  };

  // Step 1 -------------------------------------------------------------------

  Widget _goalStep(OnboardingDraft d) => _StepBody(
    emoji: '🎯',
    title: 'What do you want to finish?',
    subtitle: widget.fromNewProject
        ? 'A new project, set up in a few questions.'
        : 'A few questions, then you leave with a plan and a booked first '
              'week.',
    children: [
      const _Label('What kind of goal is it?'),
      _Chips(
        children: [
          for (final o in goalTypes)
            ChoiceChip(
              key: ValueKey('welcome-type-${o.id}'),
              label: Text('${o.emoji}  ${o.label}'),
              selected: d.goalType == o.id,
              onSelected: (on) =>
                  _update((x) => x.copyWith(goalType: () => on ? o.id : null)),
            ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: TextField(
          key: const ValueKey('welcome-title'),
          controller: _title,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onChanged: (v) => _update((x) => x.copyWith(goalTitle: v)),
          onSubmitted: (_) => _next(),
          decoration: const InputDecoration(
            labelText: 'Your goal',
            hintText: 'e.g. Finish the first draft of my novel',
            prefixIcon: Icon(Icons.flag_circle_rounded),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: TextField(
          key: const ValueKey('welcome-project-name'),
          controller: _projectName,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (v) => _update((x) => x.copyWith(projectName: v)),
          decoration: const InputDecoration(
            labelText: 'Project name (optional)',
            hintText: 'Same as the goal if left empty',
            prefixIcon: Icon(Icons.rocket_launch_rounded),
          ),
        ),
      ),
      const _Label('Project colour'),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: ProjectColorPicker(
          key: const ValueKey('welcome-color'),
          keyPrefix: 'welcome-color',
          // Until one is picked: the default the project will get.
          selectedValue: d.projectColor ??
              ref.read(projectServiceProvider).nextProjectColor(),
          onSelected: (v) => _update((x) => x.copyWith(projectColor: () => v)),
        ),
      ),
    ],
  );

  // Step 2 -------------------------------------------------------------------

  Future<void> _pickDeadline(OnboardingDraft d) async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: d.deadline ?? DateTime(today.year, today.month + 1, today.day),
      firstDate: today,
      lastDate: DateTime(today.year + 10),
    );
    if (picked != null) {
      await _update((x) => x.copyWith(deadline: () => dateOnly(picked)));
    }
  }

  Widget _deadlineStep(OnboardingDraft d) {
    final theme = Theme.of(context);
    final today = ref.watch(todayProvider);
    final quick = <(String, String, DateTime)>[
      ('2w', 'In 2 weeks', addDays(today, 14)),
      ('1m', 'In 1 month', DateTime(today.year, today.month + 1, today.day)),
      ('3m', 'In 3 months', DateTime(today.year, today.month + 3, today.day)),
      ('6m', 'In 6 months', DateTime(today.year, today.month + 6, today.day)),
    ];
    final days = d.deadline?.difference(today).inDays;
    return _StepBody(
      emoji: '🗓️',
      title: 'By when?',
      subtitle: 'A real date makes it easier to plan backwards.',
      children: [
        _Chips(
          children: [
            for (final (k, label, date) in quick)
              ChoiceChip(
                key: ValueKey('welcome-deadline-$k'),
                label: Text(label),
                selected: d.deadline == date,
                onSelected: (_) =>
                    _update((x) => x.copyWith(deadline: () => date)),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              key: const ValueKey('welcome-deadline'),
              leading: const Icon(Icons.flag_rounded, size: 32),
              title: Text(
                d.deadline == null ? 'Pick a date' : longDate(d.deadline!),
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(switch (days) {
                null => 'Or choose one above',
                0 => 'Today',
                1 => 'Tomorrow',
                _ => 'In $days days',
              }),
              trailing: const Icon(Icons.edit_calendar_rounded),
              onTap: () => _pickDeadline(d),
            ),
          ),
        ),
      ],
    );
  }

  // Steps 3 and 4 --------------------------------------------------------------

  Widget _multiChips(
    String prefix,
    List<OnboardingOption> options,
    List<String> selected,
    OnboardingDraft Function(OnboardingDraft, List<String>) apply,
  ) => _Chips(
    children: [
      for (final o in options)
        FilterChip(
          key: ValueKey('$prefix-${o.id}'),
          label: Text('${o.emoji}  ${o.label}'),
          selected: selected.contains(o.id),
          onSelected: (on) => _update((x) {
            final current = prefix == 'welcome-obstacle'
                ? x.obstacles
                : x.helps;
            // Keep the order of the options.
            final next = [
              for (final p in options)
                if (p.id == o.id ? on : current.contains(p.id)) p.id,
              // Answers from a newer app version are kept.
              for (final id in current)
                if (!options.any((p) => p.id == id)) id,
            ];
            return apply(x, next);
          }),
        ),
    ],
  );

  Widget _obstaclesStep(OnboardingDraft d) => _StepBody(
    emoji: '🧱',
    title: 'What usually gets in the way?',
    subtitle: 'Pick any that fit, or none. Only you see these answers.',
    children: [
      _multiChips(
        'welcome-obstacle',
        obstacleOptions,
        d.obstacles,
        (x, v) => x.copyWith(obstacles: v),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: TextField(
          key: const ValueKey('welcome-obstacle-note'),
          controller: _note,
          maxLength: 500,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (v) => _update((x) => x.copyWith(obstacleNote: v)),
          decoration: const InputDecoration(
            labelText: 'Anything else? (optional)',
          ),
        ),
      ),
    ],
  );

  Widget _helpsStep(OnboardingDraft d) => _StepBody(
    emoji: '🛟',
    title: 'What would help?',
    subtitle: 'We use this to set up your plan. "Shorter sessions" starts '
        'you with 25-minute blocks.',
    children: [
      _multiChips(
        'welcome-help',
        helpOptions,
        d.helps,
        (x, v) => x.copyWith(helps: v),
      ),
    ],
  );

  // Step 5 -------------------------------------------------------------------

  Widget _timeStep(OnboardingDraft d) {
    final theme = Theme.of(context);
    final proposal = _proposal(d);
    final problem = d.timeProblem;
    return _StepBody(
      emoji: '⏰',
      title: 'When can you work on it?',
      subtitle: 'Pick the days, a start and an end time. The lengths below '
          'fill in the end for you.',
      children: [
        const _Label('Days'),
        _Chips(
          children: [
            for (var day = 1; day <= 7; day++)
              FilterChip(
                key: ValueKey('welcome-day-$day'),
                label: Text(weekdayShortNames[day - 1]),
                selected: d.weekdays.contains(day),
                onSelected: (on) => _update(
                  (x) => x.copyWith(
                    weekdays: on
                        ? {...x.weekdays, day}
                        : ({...x.weekdays}..remove(day)),
                  ),
                ),
              ),
          ],
        ),
        const _Label('Part of the day'),
        _Chips(
          children: [
            for (final p in PartOfDay.values)
              ChoiceChip(
                key: ValueKey('welcome-part-${p.name}'),
                label: Text('${p.emoji}  ${p.label}'),
                selected: d.partOfDay == p,
                // A preset: fills in the part of the day's usual start.
                onSelected: (on) => _update(
                  (x) => x.copyWith(
                    partOfDay: () => on ? p : null,
                    startTime: () => null,
                  ),
                ),
              ),
          ],
        ),
        _TimeTile(
          key: const ValueKey('welcome-start-time'),
          id: 'start',
          icon: Icons.schedule_rounded,
          label: 'Starts',
          time: d.effectiveStart,
          emptyText: 'No start time yet',
          onTap: _pickStart,
        ),
        _TimeTile(
          key: const ValueKey('welcome-end-time'),
          id: 'end',
          icon: Icons.timer_off_outlined,
          label: 'Ends',
          time: d.endTime ?? d.effectiveEnd,
          emptyText: 'No end time yet',
          onTap: _pickEnd,
        ),
        const _Label('How long each time'),
        _Chips(
          children: [
            for (final m in sessionLengths)
              ChoiceChip(
                key: ValueKey('welcome-length-$m'),
                label: Text('$m min'),
                selected: d.effectiveStart == null
                    ? d.sessionMinutes == m
                    : d.effectiveMinutes == m,
                // A preset: the end follows the start by m minutes.
                onSelected: (_) => _update(
                  (x) => x.copyWith(minutes: () => m, endTime: () => null),
                ),
              ),
          ],
        ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: OverlapMessageCard(
              key: const ValueKey('welcome-too-late'),
              title: switch (problem) {
                TimeProblem.endNotAfterStart => 'End before start',
                TimeProblem.pastMidnight => 'Ends after midnight',
              },
              message: switch (problem) {
                TimeProblem.endNotAfterStart =>
                  'The end time must come after the start '
                      '(${d.effectiveStart}). Sessions end by midnight: for a '
                      'late session, end at 23:59 or start earlier.',
                TimeProblem.pastMidnight =>
                  'A ${d.sessionMinutes}-minute session from '
                      '${d.effectiveStart} runs past midnight. Sessions end '
                      'by midnight: pick an earlier start, a shorter length '
                      'or an end time.',
              },
            ),
          ),
        if (d.weekdays.isNotEmpty && !proposal.isEmpty) ...[
          const _Label('Your time blocks'),
          for (final b in proposal.blocks)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  key: ValueKey(
                    'welcome-block-${(b.weekdays.toList()..sort()).join()}',
                  ),
                  leading: const Icon(Icons.event_repeat_rounded),
                  title: Text(
                    '${describeRecurrence(WeeklyRecurrence(b.weekdays))} '
                    '${b.start}–${b.end}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
            ),
          if (proposal.overlapMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _OverlapNote(
                key: const ValueKey('welcome-clash'),
                message: proposal.overlapMessage!,
              ),
            ),
        ],
      ],
    );
  }

  // Step 6 -------------------------------------------------------------------

  Future<void> _setTasks(List<String> tasks) => _update(
    (x) => x.copyWith(tasks: () => tasks, tasksEdited: true),
  );

  Widget _tasksStep(OnboardingDraft d) {
    final tasks = d.tasks ?? const <String>[];
    _syncTaskControllers(tasks);
    final hints = starterTasksFor(d.goalType);
    return _StepBody(
      emoji: '🪜',
      title: 'Your first steps',
      subtitle: 'The greyed-out text is an example for this kind of goal. '
          'Write your own steps; empty ones are left out, and you can '
          'change them any time.',
      children: [
        for (var i = 0; i < _taskControllers.length; i++)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: ValueKey('welcome-task-$i'),
                    controller: _taskControllers[i],
                    maxLength: 120,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => _setTasks(
                      [for (final c in _taskControllers) c.text],
                    ),
                    decoration: InputDecoration(
                      labelText: 'Step ${i + 1}',
                      // The template suggestion, as a placeholder only.
                      hintText: i < hints.length ? hints[i] : null,
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      counterText: '',
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey('welcome-task-delete-$i'),
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => _setTasks([
                    for (var j = 0; j < _taskControllers.length; j++)
                      if (j != i) _taskControllers[j].text,
                  ]),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('welcome-add-task'),
              onPressed: _taskControllers.length >= 10
                  ? null
                  : () => _setTasks([
                      for (final c in _taskControllers) c.text,
                      '',
                    ]),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add a step'),
            ),
          ),
        ),
      ],
    );
  }

  // Step 7 -------------------------------------------------------------------

  Widget _firstWeekStep(OnboardingDraft d) {
    final theme = Theme.of(context);
    final now = ref.read(clockProvider)();
    final sessions = firstWeekSessions(_proposal(d).blocks, now);
    final firstTask = (d.tasks ?? const <String>[]).firstWhere(
      (t) => t.trim().isNotEmpty,
      orElse: () => '',
    );
    return _StepBody(
      emoji: '🚀',
      title: 'Your first week',
      subtitle: '${d.goalTitle.trim()} · by ${longDate(d.deadline!)}',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Card(
            key: const ValueKey('welcome-week'),
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (sessions.isEmpty)
                    const ListTile(
                      title: Text('Your first session is next week.'),
                    ),
                  for (final s in sessions)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.event_available_rounded),
                      title: Text(
                        '${weekdayShortNames[s.date.weekday - 1]} '
                        '${s.date.day}/${s.date.month}',
                      ),
                      trailing: Text(
                        '${s.start}–${s.end}',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  if (firstTask.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.play_arrow_rounded),
                      title: const Text('Start with'),
                      subtitle: Text(firstTask),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: _NotificationsCard(
            permission: _permission,
            onAllow: _askPermission,
            onDecline: _declinePermission,
            testReminders: _reminderCheckSupported,
            declined: _reminderCheckDone && _permission == _Permission.denied,
            checkDone: _reminderCheckDone,
            onCheckResolved: () => setState(() => _reminderCheckDone = true),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: _ProCard(),
        ),
      ],
    );
  }
}

/// The reminders explanation and the permission request (moved here from
/// "the first reminder exists"; existing users keep the old path).
///
/// In the mobile apps ([testReminders]) the permission answer sends a test
/// reminder at once and asks whether it arrived ([ReminderTestCard]); setup
/// finishes only after "I got it" or "Skip this check" (docs/NOTIFICATIONS.md
/// "Reminder check"). "Not now" skips the reminders and the test.
class _NotificationsCard extends StatelessWidget {
  final _Permission permission;
  final VoidCallback onAllow;
  final VoidCallback onDecline;
  final bool testReminders;

  /// "Not now" was tapped (reminders and the test skipped).
  final bool declined;
  final bool checkDone;
  final VoidCallback onCheckResolved;

  const _NotificationsCard({
    required this.permission,
    required this.onAllow,
    required this.onDecline,
    required this.testReminders,
    required this.declined,
    required this.checkDone,
    required this.onCheckResolved,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const ValueKey('welcome-notifications'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('🔔  Two reminders per block', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text('• 15 minutes before, so you can wrap up what you are '
                'doing.'),
            const Text('• At the start, with a "Start focus" button that '
                'opens the timer.'),
            const SizedBox(height: 12),
            switch (permission) {
              _Permission.notAsked => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('welcome-allow-notifications'),
                    onPressed: onAllow,
                    icon: const Icon(Icons.notifications_active_rounded),
                    label: const Text('Turn on reminders'),
                  ),
                  TextButton(
                    key: const ValueKey('welcome-skip-notifications'),
                    onPressed: onDecline,
                    child: const Text('Not now'),
                  ),
                  if (testReminders)
                    Text(
                      "Next, we'll send a test reminder to check it reaches "
                      'you.',
                      key: const ValueKey('welcome-reminder-gate'),
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
              _Permission.granted when !testReminders => const Text(
                'Reminders are on. You can change them in Settings.',
                key: ValueKey('welcome-notifications-on'),
              ),
              _Permission.denied when !testReminders || declined => const Text(
                'No reminders for now. You can allow them later in your '
                "phone's settings.",
                key: ValueKey('welcome-notifications-off'),
              ),
              // Allowed or refused in the system dialog: test it either
              // way (a refused permission leads to the fix guide).
              _ => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (permission == _Permission.granted)
                    const Text(
                      'Reminders are on. You can change them in Settings.',
                      key: ValueKey('welcome-notifications-on'),
                    ),
                  const SizedBox(height: 8),
                  ReminderTestCard(
                    source: ReminderTestSource.setup,
                    // Not again when coming back to this step after answering.
                    sendOnStart: !checkDone,
                    onResolved: (_) => onCheckResolved(),
                  ),
                  if (!checkDone) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Answer the test, or skip it, to start your plan.',
                      key: const ValueKey('welcome-reminder-gate'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            },
          ],
        ),
      ),
    );
  }
}

/// What Pro will add. No price and no payment step.
class _ProCard extends StatelessWidget {
  const _ProCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const ValueKey('welcome-pro'),
      margin: EdgeInsets.zero,
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('✨  Coming with Pro', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text('• A one-tap breakdown of any goal into clear steps.'),
            const Text('• A weekly review that learns what gets in your way.'),
            const SizedBox(height: 8),
            Text(
              'Everything you set up today stays free.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Step 5: a start or end time in use, shown clearly, with a way to change
/// it (keys `welcome-<id>-time-label` and `welcome-<id>-time-change`).
class _TimeTile extends StatelessWidget {
  final String id;
  final IconData icon;
  final String label;
  final ClockTime? time;
  final String emptyText;
  final VoidCallback onTap;

  const _TimeTile({
    super.key,
    required this.id,
    required this.icon,
    required this.label,
    required this.time,
    required this.emptyText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = time;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 12, 0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t == null ? emptyText : '$label at $t',
              key: ValueKey('welcome-$id-time-label'),
              style: theme.textTheme.titleMedium,
            ),
          ),
          TextButton.icon(
            key: ValueKey('welcome-$id-time-change'),
            onPressed: onTap,
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: Text(t == null ? 'Set time' : 'Change'),
          ),
        ],
      ),
    );
  }
}

/// Step 5: a calm note that the new block overlaps other blocks. It never
/// blocks Next: the block is created and shows side by side in the week.
class _OverlapNote extends StatelessWidget {
  final String message;

  const _OverlapNote({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: scheme.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Heads up: this overlaps another block',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _Chips extends StatelessWidget {
  final List<Widget> children;

  const _Chips({required this.children});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Wrap(spacing: 8, runSpacing: 8, children: children),
  );
}

class _StepBody extends StatelessWidget {
  final String emoji;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  const _StepBody({
    required this.emoji,
    required this.title,
    this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(emoji, style: const TextStyle(fontSize: 40)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text(title, style: theme.textTheme.headlineSmall),
        ),
        if (subtitle != null) NoteText(subtitle!),
        ...children,
      ],
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int step;
  final bool canGoNext;
  final String nextLabel;
  final bool saving;
  final VoidCallback onBack;
  final VoidCallback onNext;

  const _BottomBar({
    required this.step,
    required this.canGoNext,
    required this.nextLabel,
    required this.saving,
    required this.onBack,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 52)),
      textStyle: WidgetStatePropertyAll(theme.textTheme.titleMedium),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
    );
    final isLast = step == OnboardingDraft.lastStep;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          if (step > 0)
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('welcome-back'),
                style: style,
                onPressed: saving ? null : onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Back'),
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: 12),
          Expanded(
            child: isLast
                ? FilledButton.icon(
                    key: const ValueKey('welcome-finish'),
                    style: style,
                    onPressed: canGoNext ? onNext : null,
                    icon: saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: const Text('Start my plan'),
                  )
                : FilledButton.icon(
                    key: const ValueKey('welcome-next'),
                    style: style,
                    onPressed: canGoNext ? onNext : null,
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(nextLabel),
                  ),
          ),
        ],
      ),
    );
  }
}
