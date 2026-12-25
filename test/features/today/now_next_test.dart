import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/features/projects/domain/sessions.dart';
import 'package:habit_quest/features/projects/models/projects_data.dart';
import 'package:habit_quest/features/projects/models/session_mark.dart';
import 'package:habit_quest/features/projects/models/session_override.dart';
import 'package:habit_quest/features/projects/models/time_block.dart';
import 'package:habit_quest/features/today/today.dart';

import '../../helpers/fixtures.dart';
import '../projects/helpers.dart';

void main() {
  // Wednesday 18 Nov 2026; every "now" below is a fake clock on that day.
  DateTime at(int h, [int m = 0]) => DateTime(2026, 11, 18, h, m);

  ProjectsData data({
    List<TimeBlock> blocks = const [],
    List<SessionOverride> overrides = const [],
    List<SessionMark> marks = const [],
  }) => ProjectsData.fromRecords(
    projects: [
      project('p1', name: 'Content'),
      project('p2', name: 'Old', archived: true),
      project('p3', name: 'Garden'),
    ],
    timeBlocks: blocks,
    sessionOverrides: overrides,
    sessionMarks: marks,
  );

  // Wednesday: 09:00–10:00 (a1), 11:00–12:00 (a2, Garden), 15:00–16:00 (a3).
  final day = [
    weekly('a1', days: {3}, start: '09:00', end: '10:00'),
    weekly('a2', projectId: 'p3', days: {3}, start: '11:00', end: '12:00'),
    weekly('a3', days: {3}, start: '15:00', end: '16:00'),
    // Archived: never now nor next.
    weekly('x1', projectId: 'p2', days: {3}, start: '09:00', end: '18:00'),
    // Thursday only.
    weekly('t1', days: {4}, start: '08:00', end: '09:00'),
  ];

  group('nowAndNextSessions', () {
    test('a session running: it is "now", the one after it is "next"', () {
      final r = nowAndNextSessions(data(blocks: day), now: at(9, 30));
      expect(r.current?.timeBlockId, 'a1');
      expect(r.next?.timeBlockId, 'a2');
    });

    test('the start minute counts as running, the end minute does not', () {
      expect(
        nowAndNextSessions(data(blocks: day), now: at(9)).current?.timeBlockId,
        'a1',
      );
      final atEnd = nowAndNextSessions(data(blocks: day), now: at(10));
      expect(atEnd.current, isNull);
      expect(atEnd.next?.timeBlockId, 'a2');
    });

    test('in a gap: nothing now, the next one today', () {
      final r = nowAndNextSessions(data(blocks: day), now: at(12, 30));
      expect(r.current, isNull);
      expect(r.next?.timeBlockId, 'a3');
    });

    test('the last one of the day running: nothing next today', () {
      final r = nowAndNextSessions(data(blocks: day), now: at(15, 10));
      expect(r.current?.timeBlockId, 'a3');
      expect(r.next, isNull, reason: "Thursday's block is not today's next");
    });

    test('after the last one: neither', () {
      final r = nowAndNextSessions(data(blocks: day), now: at(17));
      expect(r.current, isNull);
      expect(r.next, isNull);
    });

    test('nothing today at all: neither', () {
      final r = nowAndNextSessions(
        data(
          blocks: [
            weekly('t1', days: {4}),
          ],
        ),
        now: at(10),
      );
      expect(r.current, isNull);
      expect(r.next, isNull);
    });

    test('moves and skips are applied', () {
      final r = nowAndNextSessions(
        data(
          blocks: day,
          overrides: [
            // a1 moved from 09:00 to 13:00–14:00 today; a2 skipped.
            SessionOverride.moved(
              timeBlockId: 'a1',
              date: d(2026, 11, 18),
              newDate: d(2026, 11, 18),
              startTime: hm('13:00'),
              endTime: hm('14:00'),
              updatedAt: DateTime.utc(2026, 11, 17),
            ),
            SessionOverride(
              timeBlockId: 'a2',
              date: d(2026, 11, 18),
              kind: SessionOverrideKind.skipped,
              updatedAt: DateTime.utc(2026, 11, 17),
            ),
          ],
        ),
        now: at(9, 30),
      );
      expect(r.current, isNull, reason: 'a1 left 09:00');
      expect(r.next?.timeBlockId, 'a1');
      expect(r.next?.moved, isTrue);
    });

    test('next skips attended and already focused sessions', () {
      final r = nowAndNextSessions(
        data(
          blocks: day,
          marks: [
            SessionMark(
              timeBlockId: 'a2',
              date: d(2026, 11, 18),
              attended: true,
              updatedAt: DateTime.utc(2026, 11, 18),
            ),
          ],
        ),
        now: at(9, 30),
        hasFocusSession: (id, _) => id == 'a3',
      );
      expect(r.current?.timeBlockId, 'a1');
      expect(r.next, isNull);
    });

    test('overlapping sessions: the focused one is "now", the other is not '
        'next', () {
      final blocks = [
        weekly('a1', days: {3}, start: '09:00', end: '11:00'),
        weekly('b1', projectId: 'p3', days: {3}, start: '10:00', end: '12:00'),
        weekly('c1', days: {3}, start: '14:00', end: '15:00'),
      ];
      final plain = nowAndNextSessions(data(blocks: blocks), now: at(10, 30));
      expect(plain.current?.timeBlockId, 'a1');
      expect(plain.next?.timeBlockId, 'c1');

      final focused = nowAndNextSessions(
        data(blocks: blocks),
        now: at(10, 30),
        focusKey: 'b1|2026-11-18',
      );
      expect(focused.current?.timeBlockId, 'b1');
    });
  });

  test('isSessionNow and timeLeftLabel', () {
    final s = expandSessions(
      weekly('a1', days: {3}, start: '09:00', end: '10:30'),
      from: d(2026, 11, 18),
      to: d(2026, 11, 18),
    ).single;
    expect(isSessionNow(s, at(8, 59)), isFalse);
    expect(isSessionNow(s, at(9)), isTrue);
    expect(isSessionNow(s, at(10, 29)), isTrue);
    expect(isSessionNow(s, at(10, 30)), isFalse);
    expect(timeLeftLabel(s, at(9)), '1 h 30 min left');
    expect(timeLeftLabel(s, at(9, 30)), '1 h left');
    expect(timeLeftLabel(s, at(10, 15)), '15 min left');
    expect(timeLeftLabel(s, DateTime(2026, 11, 18, 10, 29, 30)), '1 min left');
  });

  group('upcomingSessionConflicts', () {
    final blocks = [
      // Wednesday clash: a1 09:00–11:00 vs g1 (Garden) 10:00–12:00.
      weekly('a1', label: 'Write', days: {3}, start: '09:00', end: '11:00'),
      weekly('g1', projectId: 'p3', days: {3}, start: '10:00', end: '12:00'),
      // Friday clash: f1 vs f2.
      weekly('f1', days: {5}, start: '14:00', end: '16:00'),
      weekly('f2', projectId: 'p3', days: {5}, start: '15:00', end: '17:00'),
      // Touching ends never clash.
      weekly('t1', days: {4}, start: '10:00', end: '11:00'),
      weekly('t2', days: {4}, start: '11:00', end: '12:00'),
      // Archived projects are left out.
      weekly('x1', projectId: 'p2', days: {4}, start: '10:00', end: '12:00'),
    ];

    test('lists each overlapping pair, by day, across projects', () {
      final c = upcomingSessionConflicts(data(blocks: blocks), now: at(8));
      expect(c.map((x) => '${x.first.timeBlockId}+${x.second.timeBlockId}'), [
        'a1+g1', // Wed 18
        'f1+f2', // Fri 20
        'a1+g1', // Wed 25 (still within the 7 days ahead)
      ]);
      expect(c.first.date, d(2026, 11, 18));
      expect(c.first.key, 'a1|2026-11-18+g1|2026-11-18');
      expect(conflictingBlockCount(c), 4);
    });

    test('a pair whose shared time has passed is left out', () {
      final c = upcomingSessionConflicts(data(blocks: blocks), now: at(11));
      expect(c.first.timeBlockId, 'f1');
    });

    test('moving or skipping one session clears that pair', () {
      final c = upcomingSessionConflicts(
        data(
          blocks: blocks,
          overrides: [
            SessionOverride(
              timeBlockId: 'g1',
              date: d(2026, 11, 18),
              kind: SessionOverrideKind.skipped,
              updatedAt: DateTime.utc(2026, 11, 17),
            ),
            SessionOverride.moved(
              timeBlockId: 'f2',
              date: d(2026, 11, 20),
              newDate: d(2026, 11, 20),
              startTime: hm('16:00'),
              endTime: hm('18:00'),
              updatedAt: DateTime.utc(2026, 11, 17),
            ),
          ],
        ),
        now: at(8),
      );
      expect(c.map((x) => x.key), ['a1|2026-11-25+g1|2026-11-25']);
    });

    test('no overlaps: empty', () {
      expect(
        upcomingSessionConflicts(
          data(blocks: day.take(3).toList()),
          now: at(8),
        ),
        isEmpty,
      );
    });
  });
}

extension on SessionConflict {
  String get timeBlockId => first.timeBlockId;
}
