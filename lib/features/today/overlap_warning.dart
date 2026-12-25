/// Today's overlap warning: a small dismissible card while sessions overlap
/// ([upcomingSessionConflicts]), and the sheet listing each pair with ways
/// to fix it (edit either block, or move / skip one session).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/providers.dart';
import '../projects/models/projects_data.dart';
import '../projects/models/session.dart';
import '../projects/projects_providers.dart';
import '../projects/ui/missed_block_sheet.dart';
import '../projects/ui/time_block_form_sheet.dart';
import '../projects/ui/widgets/project_widgets.dart';
import 'today.dart';

/// The overlaps that matter now (empty while the projects load).
List<SessionConflict> watchSessionConflicts(WidgetRef ref) {
  final data = ref.watch(projectsDataProvider).value;
  if (data == null) return const [];
  return upcomingSessionConflicts(data, now: ref.watch(clockProvider)());
}

/// Identity of a set of conflicts by the pairs of BLOCKS involved, so a
/// dismissed weekly clash stays dismissed as the days pass; a new clash
/// (another pair of blocks) brings the card back.
String conflictSignature(Iterable<SessionConflict> conflicts) {
  final pairs = {
    for (final c in conflicts)
      ([c.first.timeBlockId, c.second.timeBlockId]..sort()).join('+'),
  }.toList()..sort();
  return pairs.join(',');
}

/// The signature the user dismissed the warning for (this app run only).
class OverlapWarningDismissal extends Notifier<String?> {
  @override
  String? build() => null;

  void dismiss(String signature) => state = signature;
}

final overlapWarningDismissalProvider =
    NotifierProvider<OverlapWarningDismissal, String?>(
      OverlapWarningDismissal.new,
    );

/// "2 time blocks overlap": opens [showConflictsSheet]. Hidden when nothing
/// overlaps or the user dismissed this very set of clashes.
class OverlapWarningCard extends ConsumerWidget {
  const OverlapWarningCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conflicts = watchSessionConflicts(ref);
    if (conflicts.isEmpty) return const SizedBox.shrink();
    final signature = conflictSignature(conflicts);
    if (ref.watch(overlapWarningDismissalProvider) == signature) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final blocks = conflictingBlockCount(conflicts);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        key: const ValueKey('today-overlap-warning'),
        margin: EdgeInsets.zero,
        color: scheme.secondaryContainer,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showConflictsSheet(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(
              children: [
                Icon(
                  Icons.event_repeat_rounded,
                  color: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$blocks time blocks overlap',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Take a look when you have a moment.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('today-overlap-warning-dismiss'),
                  tooltip: 'Dismiss',
                  icon: const Icon(Icons.close_rounded),
                  color: scheme.onSecondaryContainer,
                  onPressed: () => ref
                      .read(overlapWarningDismissalProvider.notifier)
                      .dismiss(signature),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lists every overlapping pair (projects, labels, days, times) with
/// "Edit block" and "Move or skip" on each session. Stays up to date as
/// fixes land; says so when nothing overlaps any more.
Future<void> showConflictsSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const ConflictsSheet(),
    );

class ConflictsSheet extends ConsumerWidget {
  const ConflictsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final data = ref.watch(projectsDataProvider).value;
    final conflicts = watchSessionConflicts(ref);
    return ConstrainedBox(
      key: const ValueKey('conflicts-sheet'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text('Overlapping time', style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              conflicts.isEmpty
                  ? 'All clear. Nothing overlaps any more.'
                  : 'These blocks share the same time. Change one block, or '
                        'move or skip a single session.',
              key: conflicts.isEmpty ? const ValueKey('conflicts-none') : null,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (data != null)
            for (final c in conflicts) _ConflictCard(conflict: c, data: data),
        ],
      ),
    );
  }
}

class _ConflictCard extends StatelessWidget {
  final SessionConflict conflict;
  final ProjectsData data;

  const _ConflictCard({required this.conflict, required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: ValueKey('conflict-${conflict.key}'),
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(shortDate(conflict.date), style: theme.textTheme.titleSmall),
            for (final s in [conflict.first, conflict.second])
              _ConflictSession(conflict: conflict, session: s, data: data),
          ],
        ),
      ),
    );
  }
}

class _ConflictSession extends StatelessWidget {
  final SessionConflict conflict;
  final Session session;
  final ProjectsData data;

  const _ConflictSession({
    required this.conflict,
    required this.session,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = session;
    final project = data.project(s.projectId);
    final block = data.timeBlock(s.timeBlockId);
    final label = s.label?.trim();
    final name = project?.name ?? 'Project';
    final title = label == null || label.isEmpty ? name : '$label · $name';
    final id = '${conflict.key}-${s.key}';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 6,
            height: 40,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: projectColor(s.projectId, project?.colorValue),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                Text(
                  '${s.startTime}–${s.endTime}${s.moved ? ' (moved)' : ''}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Wrap(
                  spacing: 4,
                  children: [
                    if (project != null && block != null)
                      TextButton.icon(
                        key: ValueKey('conflict-edit-$id'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => showTimeBlockForm(
                          context,
                          project: project,
                          block: block,
                        ),
                        icon: const Icon(Icons.edit_calendar_rounded),
                        label: const Text('Edit block'),
                      ),
                    TextButton.icon(
                      key: ValueKey('conflict-move-$id'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => showMissedBlockSheet(
                        context,
                        session: s,
                        forConflict: true,
                      ),
                      icon: const Icon(Icons.event_repeat_rounded),
                      label: const Text('Move or skip'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
