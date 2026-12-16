import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/features/onboarding/models/goal_profile.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/domain/bad_day.dart';
import 'package:habit_quest/features/projects/domain/goal_progress.dart';
import 'package:habit_quest/features/projects/domain/overlap.dart';
import 'package:habit_quest/features/projects/domain/project_events.dart';
import 'package:habit_quest/features/projects/domain/project_service.dart';
import 'package:habit_quest/features/projects/domain/sessions.dart';
import 'package:habit_quest/features/projects/models/goal.dart';
import 'package:habit_quest/features/projects/models/projects_data.dart';
import 'package:habit_quest/features/projects/models/session_mark.dart';
import 'package:habit_quest/features/projects/models/session_override.dart';
import 'package:habit_quest/features/projects/models/time_block.dart';

import 'helpers.dart';

/// Project p1 "Thesis", block b1 Mon/Wed/Fri 19:00–19:45 since Thu 1 Jan
/// 2026. Mon 5, Wed 7, Fri 9, Mon 12, Wed 14, Fri 16 Jan are its sessions.
void main() {
  DateTime d(int day) => DateTime(2026, 1, day);
  final stamp = DateTime.utc(2026, 1, 1);
  const mwf = {1, 3, 5};

  SessionMark attended(String block, DateTime day) => SessionMark(
    timeBlockId: block,
    date: day,
    attended: true,
    updatedAt: stamp,
  );

  SessionOverride skipped(String block, DateTime day) => SessionOverride(
    timeBlockId: block,
    date: day,
    kind: SessionOverrideKind.skipped,
    updatedAt: stamp,
  );

  ProjectsData data({
    List<SessionMark> marks = const [],
    List<SessionOverride> overrides = const [],
    List<TimeBlock>? blocks,
    List<Goal> goals = const [],
    bool archived = false,
  }) => ProjectsData.fromRecords(
    projects: [project('p1', name: 'Thesis', archived: archived)],
    goals: goals,
    timeBlocks:
        blocks ?? [weekly('b1', days: mwf, start: '19:00', end: '19:45')],
    sessionMarks: marks,
    sessionOverrides: overrides,
  );

  bool noFocus(String _, DateTime _) => false;

  group('two sessions in a row → one lighter-plan offer', () {
    test('a skip then a slipped session make a run of two', () {
      final x = data(
        marks: [attended('b1', d(5))],
        overrides: [skipped('b1', d(7))],
      );
      final run = trailingSkipRun(
        x,
        'p1',
        now: DateTime(2026, 1, 10, 12),
        hasFocusSession: noFocus,
      );
      expect(run!.map((r) => r.key), ['b1|2026-01-07', 'b1|2026-01-09']);
    });

    test('one session that did not happen is not enough', () {
      final x = data(marks: [attended('b1', d(5)), attended('b1', d(7))]);
      expect(
        trailingSkipRun(
          x,
          'p1',
          now: DateTime(2026, 1, 10, 12),
          hasFocusSession: noFocus,
        ),
        isNull,
      );
    });

    test('a session still running or ahead does not count yet', () {
      final x = data(
        marks: [attended('b1', d(5))],
        overrides: [skipped('b1', d(7))],
      );
      // Fri 9 at 19:30: the session has not ended.
      expect(
        trailingSkipRun(
          x,
          'p1',
          now: DateTime(2026, 1, 9, 19, 30),
          hasFocusSession: noFocus,
        ),
        isNull,
      );
    });

    test('a kept session (attended, focus, 10 minutes) starts over', () {
      final now = DateTime(2026, 1, 12, 21);
      final withMark = data(
        overrides: [skipped('b1', d(7))],
        marks: [attended('b1', d(9))],
      );
      expect(
        trailingSkipRun(withMark, 'p1', now: now, hasFocusSession: noFocus),
        isNull,
      );
      final withFocus = data(overrides: [skipped('b1', d(7))]);
      expect(
        trailingSkipRun(
          withFocus,
          'p1',
          now: now,
          hasFocusSession: (b, day) => day == d(9),
        ),
        isNull,
      );
      final shrunk = data(
        overrides: [
          skipped('b1', d(7)),
          SessionOverride(
            timeBlockId: 'b1',
            date: d(9),
            kind: SessionOverrideKind.shrunk,
            updatedAt: stamp,
          ),
        ],
      );
      expect(
        trailingSkipRun(shrunk, 'p1', now: now, hasFocusSession: noFocus),
        isNull,
      );
    });

    test('offered once per run; a new run after a kept session offers '
        'again', () {
      final shown = <String>{};
      BadDayPrompt? next(ProjectsData x, DateTime now) => nextBadDayPrompt(
        x,
        now: now,
        hasFocusSession: noFocus,
        wasShown: shown.contains,
      );

      var x = data(
        marks: [attended('b1', d(5))],
        overrides: [skipped('b1', d(7))],
      );
      final first = next(x, DateTime(2026, 1, 10, 12));
      expect(first, isA<ShrinkOfferPrompt>());
      first as ShrinkOfferPrompt;
      expect(first.projectId, 'p1');
      expect(first.timeBlockId, 'b1');
      expect(first.id, 'shrink|p1|b1|2026-01-07');
      shown.add(first.id);
      expect(next(x, DateTime(2026, 1, 10, 13)), isNull);

      // A third one in the same run: still the same run, no new offer
      // (Mon 12 offers the week's fresh start instead).
      expect(
        next(x, DateTime(2026, 1, 12, 21)),
        isNot(isA<ShrinkOfferPrompt>()),
      );

      // Kept on Wed 14, then Fri 16 and Mon 19 slip by: a new run.
      x = data(
        marks: [attended('b1', d(5)), attended('b1', d(14))],
        overrides: [skipped('b1', d(7))],
      );
      expect(next(x, DateTime(2026, 1, 17, 12)), isNull);
      final again = next(x, DateTime(2026, 1, 19, 21));
      expect(again, isA<ShrinkOfferPrompt>());
      expect(again!.id, 'shrink|p1|b1|2026-01-16');
    });

    test('not for an archived project or one without future sessions', () {
      final x = data(overrides: [skipped('b1', d(7))], archived: true);
      expect(
        nextBadDayPrompt(
          x,
          now: DateTime(2026, 1, 10, 12),
          hasFocusSession: noFocus,
          wasShown: (_) => false,
        ),
        isNull,
      );
      final ended = data(
        overrides: [skipped('b1', d(7))],
        blocks: [
          weekly('b1', days: mwf, start: '19:00', end: '19:45', endDate: d(9)),
        ],
      );
      expect(
        nextBadDayPrompt(
          ended,
          now: DateTime(2026, 1, 10, 12),
          hasFocusSession: noFocus,
          wasShown: (_) => false,
        ),
        isNull,
      );
    });

    test('a fresh start: sessions before it are not counted', () {
      final x = data(overrides: [skipped('b1', d(7))]);
      expect(
        trailingSkipRun(
          x,
          'p1',
          now: DateTime(2026, 1, 10, 12),
          hasFocusSession: noFocus,
          since: d(8),
        ),
        isNull,
      );
    });
  });

  group('two-week check-in', () {
    final g = goal('g1', deadline: d(31)); // created Thu 1 Jan

    test('window: days 10 to 14 after the goal was created', () {
      expect(inCheckInWindow(g, d(10)), isFalse); // day 9
      expect(inCheckInWindow(g, d(11)), isTrue); // day 10
      expect(inCheckInWindow(g, DateTime(2026, 1, 15, 23)), isTrue); // day 14
      expect(inCheckInWindow(g, d(16)), isFalse); // day 15
    });

    test('offered once per goal, not for a goal marked done', () {
      final shown = <String>{};
      final x = data(goals: [g], marks: [attended('b1', d(9))]);
      BadDayPrompt? next(ProjectsData x) => nextBadDayPrompt(
        x,
        now: DateTime(2026, 1, 12, 8),
        hasFocusSession: noFocus,
        wasShown: shown.contains,
      );
      final p = next(x);
      expect(p, isA<CheckInPrompt>());
      expect(p!.id, 'checkin|g1');
      shown.add(p.id);
      // Shown once: next comes the Monday fresh start (Mon 5 and Wed 7
      // did not happen), never the check-in again.
      final again = next(x);
      expect(again, isA<FreshStartPrompt>());
      expect(again, isNot(isA<CheckInPrompt>()));

      final done = data(
        goals: [goal('g1', deadline: d(31), status: GoalStatus.done)],
        marks: [attended('b1', d(9))],
      );
      expect(
        nextBadDayPrompt(
          done,
          now: DateTime(2026, 1, 12, 8),
          hasFocusSession: noFocus,
          wasShown: {'fresh|monday|2026-01-12'}.contains,
        ),
        isNull,
      );
    });

    test("quotes the user's own words, or nothing to quote", () {
      final profile = GoalProfile(
        id: 'x1',
        goalId: 'g1',
        obstacles: const ['no_time', 'some_future_id', 'distractions'],
        obstacleNote: 'My kids wake up early',
        helps: const ['shorter_blocks'],
        createdAt: stamp,
      );
      expect(checkInQuoteLines(profile), [
        'What gets in the way: “Not enough time”, “Phone and distractions”',
        'In your words: “My kids wake up early”',
        'What would help: “Shorter sessions”',
      ]);
      expect(
        checkInQuoteLines(GoalProfile(id: 'x', goalId: 'g1', createdAt: stamp)),
        isNull,
      );
      expect(checkInQuoteLines(null), isNull);
    });
  });

  group('fresh start boundaries', () {
    test('Monday to Wednesday of a week', () {
      final x = data();
      expect(openBoundaries(x, d(11)).map((o) => o.id), isEmpty); // Sunday
      expect(openBoundaries(x, d(12)).map((o) => o.id), ['monday|2026-01-12']);
      expect(openBoundaries(x, d(14)).map((o) => o.id), ['monday|2026-01-12']);
      expect(openBoundaries(x, d(15)), isEmpty); // Thursday
    });

    test('four weeks left: 28 to 22 days before the date', () {
      final x = data(goals: [goal('g1', deadline: DateTime(2026, 2, 13))]);
      // Fri 16 Jan: 28 days left.
      expect(openBoundaries(x, d(15)), isEmpty); // 29 days
      expect(openBoundaries(x, d(16)).single.id, '4w|g1');
      expect(
        openBoundaries(x, d(16)).single.boundary,
        FreshStartBoundary.fourWeeksLeft,
      );
      expect(openBoundaries(x, d(22)).map((o) => o.id), ['4w|g1']); // 22 days
      expect(openBoundaries(x, d(23)), isEmpty); // 21 days
    });

    test('offered only with something to tuck away, once per boundary', () {
      final shown = <String>{};
      BadDayPrompt? next(ProjectsData x, {DateTime? fresh}) => nextBadDayPrompt(
        x,
        now: DateTime(2026, 1, 12, 8),
        hasFocusSession: noFocus,
        wasShown: shown.contains,
        freshStart: fresh,
      );
      // Everything kept: nothing to tuck away.
      final allKept = data(
        marks: [
          attended('b1', d(5)),
          attended('b1', d(7)),
          attended('b1', d(9)),
        ],
      );
      expect(next(allKept), isNull);

      // Fri 9 slipped by (one only, so no lighter-plan offer).
      final one = data(marks: [attended('b1', d(5)), attended('b1', d(7))]);
      expect(
        sessionsToTuckAway(
          one,
          now: DateTime(2026, 1, 12, 8),
          hasFocusSession: noFocus,
        ),
        1,
      );
      final p = next(one);
      expect(p, isA<FreshStartPrompt>());
      expect(p!.id, 'fresh|monday|2026-01-12');
      shown.add(p.id);
      expect(next(one), isNull);

      // A fresh start taken today hides Fri 9.
      shown.clear();
      expect(next(one, fresh: d(12)), isNull);
      expect(hiddenByFreshStart(d(9), d(12)), isTrue);
      expect(hiddenByFreshStart(d(12), d(12)), isFalse);
      expect(hiddenByFreshStart(d(9), null), isFalse);
    });
  });

  group('lighter options', () {
    test('shorter lengths: the next ones down', () {
      expect(shorterLengths(45), [30, 25, 20]);
      expect(shorterLengths(60), [45, 30, 25]);
      expect(shorterLengths(20), [15]);
      expect(shorterLengths(15), isEmpty);
    });

    test('fewer days keeps some, but fewer', () {
      expect(
        fewerDays(WeeklyRecurrence(mwf), {1, 3}),
        WeeklyRecurrence({1, 3}),
      );
      expect(
        fewerDays(MonthlyRecurrence({1, 15}), {15}),
        MonthlyRecurrence({15}),
      );
      expect(() => fewerDays(WeeklyRecurrence(mwf), {}), throwsArgumentError);
      expect(() => fewerDays(WeeklyRecurrence(mwf), mwf), throwsArgumentError);
    });

    test('endAfter', () {
      expect('${endAfter(hm('19:00'), 30)}', '19:30');
      expect(endAfter(hm('23:30'), 45), isNull);
    });
  });

  group('ProjectService.lightenTimeBlock', () {
    late InMemoryProjectRepository repo;
    late ProjectService service;
    late DateTime now;
    final g = goal('g1', deadline: d(30));

    setUp(() {
      now = DateTime(2026, 1, 7, 20); // Wed 7 Jan, after the session
      repo = InMemoryProjectRepository(
        seed: ProjectRecords(
          projects: [
            project('p1', name: 'Thesis'),
            project('p2'),
          ],
          goals: [g],
          timeBlocks: [
            weekly('b1', days: mwf, start: '19:00', end: '19:45', label: 'Ch'),
          ],
          sessionMarks: [attended('b1', d(5))],
        ),
      );
      var ids = 0;
      service = ProjectService(
        repo,
        now: () => now,
        idGenerator: () => 'new${++ids}',
      );
    });

    test('fewer days: past sessions and marks stay, the progress line is '
        'recalculated', () async {
      // Jan 1–30, Mon/Wed/Fri: 13 sessions, 1 attended.
      expect(
        goalSessionProgress(g, repo.getData()),
        const SessionProgress(done: 1, needed: 13),
      );
      final before = sessionsInRange(repo.getData(), from: d(1), to: d(7));
      final events = <ProjectChangeEvent>[];
      final sub = service.changes.listen(events.add);

      final lighter = await service.lightenTimeBlock(
        'b1',
        recurrence: WeeklyRecurrence({1, 3}),
      );
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      final old = repo.getData().timeBlock('b1')!;
      expect(old.endDate, d(7));
      expect(lighter.id, 'new1');
      expect(lighter.startDate, d(8));
      expect(lighter.endDate, isNull);
      expect(lighter.label, 'Ch');
      expect(lighter.recurrence, WeeklyRecurrence({1, 3}));
      // Everything up to today is untouched.
      expect(sessionsInRange(repo.getData(), from: d(1), to: d(7)), before);
      expect(repo.getData().isAttended('b1', d(5)), isTrue);
      // Fridays 9, 16, 23, 30 are gone: 9 needed, still 1 done.
      expect(
        goalSessionProgress(g, repo.getData()),
        const SessionProgress(done: 1, needed: 9),
      );
      // The reminders re-plan on these events.
      expect(events.map((e) => (e.type, e.kind)), [
        (ProjectChangeType.updated, ProjectEntityKind.timeBlock),
        (ProjectChangeType.created, ProjectEntityKind.timeBlock),
      ]);
    });

    test('shorter sessions: from tomorrow only', () async {
      await service.lightenTimeBlock('b1', endTime: hm('19:30'));
      final x = repo.getData();
      final wed = sessionsInRange(x, from: d(7), to: d(7)).single;
      final fri = sessionsInRange(x, from: d(9), to: d(9)).single;
      expect('${wed.endTime}', '19:45');
      expect(wed.timeBlockId, 'b1');
      expect('${fri.endTime}', '19:30');
      expect(fri.timeBlockId, 'new1');
      expect(goalSessionProgress(g, x).needed, 13);
    });

    test('a block without any session yet is edited in place', () async {
      await repo.save(
        ProjectRecords(
          timeBlocks: [
            weekly(
              'b9',
              projectId: 'p2',
              days: {2},
              start: '08:00',
              end: '09:00',
              startDate: d(13),
            ),
          ],
        ),
      );
      final b = await service.lightenTimeBlock('b9', endTime: hm('08:30'));
      expect(b.id, 'b9');
      expect('${repo.getData().timeBlock('b9')!.endTime}', '08:30');
      expect(repo.getData().timeBlocksOf('p2'), hasLength(1));
    });

    test('the overlap rule still applies; nothing is saved', () async {
      // p2 holds Monday 19:00–19:20 from Mon 12 (already clashing data,
      // e.g. merged from another device).
      await repo.save(
        ProjectRecords(
          timeBlocks: [
            weekly(
              'other',
              projectId: 'p2',
              days: {1},
              start: '19:00',
              end: '19:20',
              startDate: d(12),
            ),
          ],
        ),
      );
      await expectLater(
        service.lightenTimeBlock('b1', endTime: hm('19:30')),
        throwsA(isA<TimeBlockOverlapException>()),
      );
      expect(repo.getData().timeBlock('b1')!.endDate, isNull);
      expect(repo.getData().timeBlocksOf('p1'), hasLength(1));
    });

    test('refuses no change and a block without future sessions', () async {
      expect(
        () => service.lightenTimeBlock('b1', endTime: hm('19:45')),
        throwsArgumentError,
      );
      await repo.save(
        ProjectRecords(
          timeBlocks: [
            weekly(
              'b1',
              days: mwf,
              start: '19:00',
              end: '19:45',
              endDate: d(7),
            ),
          ],
        ),
      );
      expect(
        () => service.lightenTimeBlock('b1', endTime: hm('19:30')),
        throwsArgumentError,
      );
    });
  });
}
