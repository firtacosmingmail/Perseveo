import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_providers.dart';
import '../../../core/config/feature_flags.dart';
import '../../../domain/providers.dart';
import '../../focus/focus_providers.dart';
import '../domain/bad_day.dart';
import '../domain/overlap.dart';
import '../models/goal.dart';
import '../models/time_block.dart';
import '../projects_providers.dart';
import 'widgets/project_widgets.dart';

/// The bad-day kit's sheets (docs/PROJECTS.md "Bad-day kit"): make the plan
/// lighter, the two-week check-in and a fresh start.
///
/// Wording rule (same as the "plans change" sheet): never "missed",
/// "failed" or anything about streaks.

// Make the plan lighter -------------------------------------------------------

/// Opens the "make the plan lighter" sheet for [projectId] ([timeBlockId]
/// preselected when given) and sends `shrink_offered`. Resolves to `true`
/// when the plan was made lighter.
Future<bool> showShrinkPlanSheet(
  BuildContext context,
  WidgetRef ref, {
  required String projectId,
  String? timeBlockId,
  required ShrinkSource source,
}) async {
  ref.read(analyticsProvider).shrinkOffered(source);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final done = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => ShrinkPlanSheet(
      projectId: projectId,
      timeBlockId: timeBlockId,
      source: source,
    ),
  );
  if (done == true) {
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Plan updated. The lighter version starts tomorrow.'),
      ),
    );
  }
  return done == true;
}

/// Shorter sessions (same start, a shorter length) or fewer days for one of
/// the project's blocks, from tomorrow (`ProjectService.lightenTimeBlock`).
///
/// Unlike "Do 10 minutes now" on the "plans change" sheet, which turns ONE
/// session into a 10-minute focus session and leaves the plan alone, this
/// changes every session from tomorrow on.
class ShrinkPlanSheet extends ConsumerStatefulWidget {
  final String projectId;
  final String? timeBlockId;
  final ShrinkSource source;

  const ShrinkPlanSheet({
    super.key,
    required this.projectId,
    this.timeBlockId,
    required this.source,
  });

  @override
  ConsumerState<ShrinkPlanSheet> createState() => _ShrinkPlanSheetState();
}

class _ShrinkPlanSheetState extends ConsumerState<ShrinkPlanSheet> {
  String? _blockId;
  ShrinkKind? _kind;
  int? _minutes;
  Set<int>? _days;
  bool _busy = false;
  String? _error;

  void _select(TimeBlock b) {
    final shorter = shorterLengths(b.durationMinutes);
    final days = recurrenceDays(b.recurrence);
    _blockId = b.id;
    _kind = shorter.isNotEmpty
        ? ShrinkKind.shorter
        : (days.length > 1 ? ShrinkKind.fewer : null);
    _minutes = shorter.isEmpty ? null : shorter.first;
    final sorted = days.toList()..sort();
    _days = days.length > 1
        ? sorted.sublist(0, sorted.length - 1).toSet()
        : null;
    _error = null;
  }

  Future<void> _apply(TimeBlock b) async {
    final kind = _kind;
    if (_busy || kind == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(projectServiceProvider)
          .lightenTimeBlock(
            b.id,
            endTime: kind == ShrinkKind.shorter
                ? endAfter(b.startTime, _minutes!)
                : null,
            recurrence: kind == ShrinkKind.fewer
                ? fewerDays(b.recurrence, _days!)
                : null,
          );
      ref.read(analyticsProvider).shrinkAccepted(kind);
      if (mounted) Navigator.of(context).pop(true);
    } on TimeBlockOverlapException {
      if (mounted) {
        setState(
          () =>
              _error = 'That would overlap another block. Try another option.',
        );
      }
    } on Object {
      if (mounted) setState(() => _error = 'That did not work. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data =
        ref.watch(projectsDataProvider).value ??
        ref.read(projectServiceProvider).data;
    final today = ref.watch(todayProvider);
    final project = data.project(widget.projectId);
    final blocks = lightenableBlocks(data, widget.projectId, today);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    if (project == null || blocks.isEmpty) {
      return SafeArea(
        child: Padding(
          key: const ValueKey('shrink-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Text(
            'There are no upcoming sessions to change.',
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }
    var block = blocks.where((b) => b.id == _blockId).firstOrNull;
    if (block == null) {
      block =
          blocks.where((b) => b.id == widget.timeBlockId).firstOrNull ??
          blocks.first;
      _select(block);
    }
    final b = block;
    final shorter = shorterLengths(b.durationMinutes);
    final allDays = recurrenceDays(b.recurrence).toList()..sort();
    final canFewer = allDays.length > 1;
    final canApply = switch (_kind) {
      ShrinkKind.shorter => _minutes != null,
      ShrinkKind.fewer =>
        _days != null && _days!.isNotEmpty && _days!.length < allDays.length,
      null => false,
    };
    final preview = _preview(b);

    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('shrink-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 6,
                  height: 36,
                  decoration: BoxDecoration(
                    color: projectColor(project.id, project.colorValue),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Make the plan lighter',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              widget.source == ShrinkSource.afterSkips
                  ? 'The last two ${project.name} sessions did not fit your '
                        'days. A lighter plan can help more than another '
                        'reminder.'
                  : 'Pick what feels doable for ${project.name}.',
              key: const ValueKey('shrink-intro'),
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Changes start tomorrow. Everything so far stays as it is.',
              style: muted,
            ),
            if (blocks.length > 1) ...[
              const SizedBox(height: 16),
              Text('Which block', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in blocks)
                    ChoiceChip(
                      key: ValueKey('shrink-block-${x.id}'),
                      label: Text(_blockLabel(x)),
                      selected: x.id == b.id,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _select(x)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SegmentedButton<ShrinkKind>(
              key: const ValueKey('shrink-kind'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ShrinkKind.shorter,
                  label: const Text('Shorter sessions'),
                  enabled: shorter.isNotEmpty,
                ),
                ButtonSegment(
                  value: ShrinkKind.fewer,
                  label: const Text('Fewer days'),
                  enabled: canFewer,
                ),
              ],
              selected: {?_kind},
              emptySelectionAllowed: true,
              onSelectionChanged: _busy
                  ? null
                  : (s) => setState(() {
                      if (s.isNotEmpty) _kind = s.first;
                    }),
            ),
            const SizedBox(height: 12),
            if (_kind == ShrinkKind.shorter)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in shorter)
                    ChoiceChip(
                      key: ValueKey('shrink-minutes-$m'),
                      label: Text('$m min'),
                      selected: _minutes == m,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _minutes = m),
                    ),
                ],
              )
            else if (_kind == ShrinkKind.fewer) ...[
              Text('Keep these days', style: muted),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in allDays)
                    FilterChip(
                      key: ValueKey('shrink-day-$d'),
                      label: Text(_dayLabel(b.recurrence, d)),
                      selected: _days?.contains(d) ?? false,
                      onSelected: _busy
                          ? null
                          : (on) => setState(() {
                              final next = {...?_days};
                              on ? next.add(d) : next.remove(d);
                              _days = next;
                            }),
                    ),
                ],
              ),
            ] else
              Text('This block is already as light as it gets.', style: muted),
            if (preview != null) ...[
              const SizedBox(height: 12),
              Text(
                'From tomorrow: $preview',
                key: const ValueKey('shrink-preview'),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('shrink-apply'),
              onPressed: _busy || !canApply ? null : () => _apply(b),
              child: const Text('Make it lighter'),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('shrink-keep'),
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('Keep my plan'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  key: const ValueKey('shrink-error'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// "Mon, Wed · 19:00–19:30" for the chosen option, or `null`.
  String? _preview(TimeBlock b) {
    switch (_kind) {
      case ShrinkKind.shorter:
        final end = _minutes == null ? null : endAfter(b.startTime, _minutes!);
        if (end == null) return null;
        return '${describeRecurrence(b.recurrence)} · ${b.startTime}–$end';
      case ShrinkKind.fewer:
        final days = _days;
        final all = recurrenceDays(b.recurrence);
        if (days == null || days.isEmpty || days.length >= all.length) {
          return null;
        }
        return '${describeRecurrence(fewerDays(b.recurrence, days))} · '
            '${b.startTime}–${b.endTime}';
      case null:
        return null;
    }
  }

  static String _blockLabel(TimeBlock b) => [
    ?b.label,
    '${describeRecurrence(b.recurrence)} · ${b.startTime}–${b.endTime}',
  ].join(' · ');

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String _dayLabel(BlockRecurrence r, int d) => switch (r) {
    WeeklyRecurrence() => _weekdays[d - 1],
    MonthlyRecurrence() => ordinal(d),
  };
}

// The two-week check-in -------------------------------------------------------

/// Opens the two-week check-in for [goal]. "Make it lighter" opens the
/// lighter-plan sheet; "Keep going" closes it. Sends `checkin_answered`.
Future<void> showCheckInSheet(
  BuildContext context,
  WidgetRef ref, {
  required Goal goal,
}) async {
  final choice = await showModalBottomSheet<CheckInChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => CheckInSheet(goal: goal),
  );
  if (choice == null) return;
  ref.read(analyticsProvider).checkinAnswered(choice);
  // Synced with the prompt's record (docs/PROJECTS.md "Bad-day kit").
  await ref.read(badDayStoreProvider).answer(
    CheckInPrompt(goal).id,
    switch (choice) {
      CheckInChoice.lighter => 'lighter',
      CheckInChoice.keepGoing => 'keep_going',
    },
  );
  if (choice == CheckInChoice.lighter && context.mounted) {
    await showShrinkPlanSheet(
      context,
      ref,
      projectId: goal.projectId,
      source: ShrinkSource.checkIn,
    );
  }
}

/// "Two weeks in. Want to make this lighter or keep going?", quoting the
/// user's own words from the setup wizard ([checkInQuoteLines]).
class CheckInSheet extends ConsumerWidget {
  final Goal goal;

  const CheckInSheet({super.key, required this.goal});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lines = checkInQuoteLines(
      ref.read(projectServiceProvider).goalProfileOf(goal.id),
    );
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('checkin-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Two weeks in. Want to make this lighter or keep going?',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              goal.title,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (lines == null)
              Text(
                kCheckInNeutralLine,
                key: const ValueKey('checkin-neutral'),
                style: theme.textTheme.bodyLarge,
              )
            else
              Container(
                key: const ValueKey('checkin-quote'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'When you set this up, you said:',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    for (final l in lines)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(l, style: theme.textTheme.bodyLarge),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey('checkin-lighter'),
              onPressed: () => Navigator.of(context).pop(CheckInChoice.lighter),
              child: const Text('Make it lighter'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const ValueKey('checkin-keep-going'),
              onPressed: () =>
                  Navigator.of(context).pop(CheckInChoice.keepGoing),
              child: const Text('Keep going'),
            ),
          ],
        ),
      ),
    );
  }
}

// Fresh start -----------------------------------------------------------------

/// Opens the fresh-start offer. Resolves to `true` when it was taken.
Future<bool> showFreshStartSheet(
  BuildContext context, {
  required FreshStartOffer offer,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => FreshStartSheet(offer: offer),
    ) ==
    true;

/// A clean restart at a natural boundary: the sessions that did not happen
/// before today are tucked away from the lists (UI only, nothing is
/// deleted) and the week starts fresh. Sends `fresh_start_taken`.
class FreshStartSheet extends ConsumerStatefulWidget {
  final FreshStartOffer offer;

  const FreshStartSheet({super.key, required this.offer});

  @override
  ConsumerState<FreshStartSheet> createState() => _FreshStartSheetState();
}

class _FreshStartSheetState extends ConsumerState<FreshStartSheet> {
  bool _busy = false;

  Future<void> _take() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(freshStartProvider.notifier).take(ref.read(todayProvider));
      ref.read(analyticsProvider).freshStartTaken(
        switch (widget.offer.boundary) {
          FreshStartBoundary.monday => FreshStartBoundaryName.monday,
          FreshStartBoundary.fourWeeksLeft =>
            FreshStartBoundaryName.fourWeeksLeft,
        },
      );
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = widget.offer.goal;
    final title = switch (widget.offer.boundary) {
      FreshStartBoundary.monday => 'New week, fresh start',
      FreshStartBoundary.fourWeeksLeft => 'Four weeks to go',
    };
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('fresh-start-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleLarge),
            if (goal != null) ...[
              const SizedBox(height: 4),
              Text(
                goal.title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Want a clean slate? Earlier sessions that did not happen are '
              'tucked away from your lists, and today starts fresh.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Nothing is deleted. Your progress and hours stay.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey('fresh-start-take'),
              onPressed: _busy ? null : _take,
              child: const Text('Start fresh'),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('fresh-start-not-now'),
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }
}

// On app open -----------------------------------------------------------------

/// Whether the page holding [context] is the top route of its navigator.
bool _isOnTop(BuildContext context) =>
    context.mounted && (ModalRoute.of(context)?.isCurrent ?? true);

/// The shell context of the run in progress. A sheet removed without a
/// result (its page replaced by a `go`) never completes, so a run whose
/// shell is gone must not block later ones.
BuildContext? _offeringFrom;

/// On app open and on return to the foreground, after the "plans change"
/// sheets (`AppShell`): shows at most ONE bad-day prompt
/// ([nextBadDayPrompt]: a lighter plan, the two-week check-in or a fresh
/// start), remembered as shown before it opens so it never comes back.
/// Nothing while a focus session runs or another page covers the tabs.
/// Behind `FeatureFlags.missedBlock` (it builds on the missed-block path).
Future<void> offerBadDayKit(BuildContext context, WidgetRef ref) async {
  if (!ref.read(featureFlagsProvider).missedBlock) return;
  if ((_offeringFrom?.mounted ?? false) || !_isOnTop(context)) return;
  final focus = ref.read(focusServiceProvider);
  if (focus.active != null) return;
  _offeringFrom = context;
  final run = ++_offerRun;
  try {
    final store = ref.read(badDayStoreProvider);
    final prompt = nextBadDayPrompt(
      ref.read(projectServiceProvider).data,
      now: ref.read(clockProvider)(),
      hasFocusSession: focus.hasFocusSession,
      wasShown: store.wasShown,
      freshStart: ref.read(freshStartProvider),
    );
    if (prompt == null) return;
    // Synced: the prompt is not shown again on another device either.
    await switch (prompt) {
      ShrinkOfferPrompt(:final projectId) =>
        store.markShown(prompt.id, projectId: projectId),
      CheckInPrompt(:final goal) => store.markShown(prompt.id, goalId: goal.id),
      FreshStartPrompt(:final offer) =>
        store.markShown(prompt.id, goalId: offer.goal?.id),
    };
    if (!context.mounted) return;
    switch (prompt) {
      case ShrinkOfferPrompt(:final projectId, :final timeBlockId):
        await showShrinkPlanSheet(
          context,
          ref,
          projectId: projectId,
          timeBlockId: timeBlockId,
          source: ShrinkSource.afterSkips,
        );
      case CheckInPrompt(:final goal):
        await showCheckInSheet(context, ref, goal: goal);
      case FreshStartPrompt(:final offer):
        await showFreshStartSheet(context, offer: offer);
    }
  } finally {
    if (_offerRun == run) _offeringFrom = null;
  }
}

int _offerRun = 0;
