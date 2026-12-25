/// Step 5 of the onboarding wizard: turn "which days, from when to when"
/// into one weekly time block, and list the user's other blocks it
/// overlaps (the same overlap check as `ProjectService`).
///
/// The wizard books exactly the chosen start and end. Overlaps are only a
/// warning: the block is still created, and the Week view shows the
/// clashing sessions side by side. (The time-block editor outside the
/// wizard still refuses overlaps.)
library;

import '../../../core/utils/dates.dart';
import '../../projects/domain/overlap.dart';
import '../../projects/models/clock_time.dart';
import '../../projects/models/projects_data.dart';
import '../../projects/models/time_block.dart';

/// One proposed weekly block.
class ProposedBlock {
  final ClockTime start;
  final ClockTime end;

  /// ISO weekdays (1 = Monday).
  final Set<int> weekdays;

  const ProposedBlock({
    required this.start,
    required this.end,
    required this.weekdays,
  });

  @override
  bool operator ==(Object other) =>
      other is ProposedBlock &&
      other.start == start &&
      other.end == end &&
      other.weekdays.length == weekdays.length &&
      other.weekdays.containsAll(weekdays);

  @override
  int get hashCode => Object.hash(start, end, Object.hashAllUnordered(weekdays));

  @override
  String toString() =>
      'ProposedBlock(${describeRecurrence(WeeklyRecurrence(weekdays))} '
      '$start–$end)';
}

/// What [proposeBlocks] found.
class BlockProposal {
  /// The blocks to create (one, or none when nothing is chosen yet).
  final List<ProposedBlock> blocks;

  /// The user's existing blocks (any project) that the proposed ones
  /// overlap, sorted by first clash date. A warning, never a refusal.
  final List<TimeBlockClash> clashes;

  const BlockProposal({required this.blocks, this.clashes = const []});

  static const empty = BlockProposal(blocks: []);

  bool get isEmpty => blocks.isEmpty;
  bool get hasClashes => clashes.isNotEmpty;

  /// A calm, user-facing note naming each clashing project (and block
  /// label) with its days and times, or `null` without clashes.
  String? get overlapMessage {
    if (clashes.isEmpty) return null;
    final list = clashes.map(describeClash).join('; ');
    return 'This overlaps $list. You can keep it: both will show side by '
        'side in your week. Or pick another time.';
  }
}

/// e.g. `"Work" (Editing), Tue 08:00–09:00`.
String describeClash(TimeBlockClash c) {
  final name = '"${c.project?.name ?? 'Another project'}"';
  final where = c.block.label == null ? name : '$name (${c.block.label})';
  return '$where, ${describeRecurrence(c.block.recurrence)} '
      '${c.block.startTime}–${c.block.endTime}';
}

const weekdayShortNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Proposes one weekly block from [start] to [end] on [weekdays], starting
/// [today], and lists the blocks in [data] it overlaps. The times are
/// used exactly as chosen (never moved). [end] must be after [start].
BlockProposal proposeBlocks({
  required Set<int> weekdays,
  required ClockTime start,
  required ClockTime end,
  required ProjectsData data,
  required DateTime today,
}) {
  if (weekdays.isEmpty || !start.isBefore(end)) return BlockProposal.empty;
  final block = ProposedBlock(start: start, end: end, weekdays: {...weekdays});
  final candidate = TimeBlock(
    id: 'onboarding-candidate',
    projectId: 'onboarding-candidate',
    startTime: start,
    endTime: end,
    recurrence: WeeklyRecurrence({...weekdays}),
    startDate: dateOnly(today),
    createdAt: today,
  );
  return BlockProposal(
    blocks: [block],
    clashes: findTimeBlockClashes(candidate, data),
  );
}

/// The sessions of [blocks] from [now] over the next 7 days (today's
/// sessions only if they have not started yet), in time order.
List<({DateTime date, ClockTime start, ClockTime end})> firstWeekSessions(
  List<ProposedBlock> blocks,
  DateTime now,
) {
  final today = dateOnly(now);
  final out = <({DateTime date, ClockTime start, ClockTime end})>[];
  for (var i = 0; i < 7; i++) {
    final day = addDays(today, i);
    for (final b in blocks) {
      if (!b.weekdays.contains(day.weekday)) continue;
      if (i == 0 && !b.start.on(day).isAfter(now)) continue;
      out.add((date: day, start: b.start, end: b.end));
    }
  }
  out.sort((a, b) {
    final c = a.date.compareTo(b.date);
    return c != 0 ? c : a.start.compareTo(b.start);
  });
  return out;
}
