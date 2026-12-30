import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/router/app_routes.dart';
import 'package:habit_quest/data/models/completion_log.dart';
import 'package:habit_quest/features/projects/models/goal.dart';
import 'package:habit_quest/features/projects/models/projects_data.dart';
import 'package:habit_quest/features/projects/ui/widgets/project_widgets.dart';
import 'package:habit_quest/features/widgets_bridge/widget_constants.dart';
import 'package:habit_quest/features/widgets_bridge/widget_links.dart';
import 'package:habit_quest/features/widgets_bridge/widget_snapshot.dart';

import '../projects/helpers.dart';

final today = DateTime(2026, 12, 16);
final now = DateTime(2026, 12, 16, 9, 30);

ProjectsData data() => ProjectsData.fromRecords(
  projects: [
    project('p1', name: 'Study'),
    project('p2', name: 'Book'),
    project('p3', name: 'Old', archived: true),
  ],
  goals: [
    goal(
      'late',
      projectId: 'p2',
      title: 'Draft',
      deadline: DateTime(2027, 3, 1),
    ),
    goal('exam', title: 'Exam', deadline: DateTime(2027, 1, 22)),
    goal('today', title: 'Form', deadline: DateTime(2026, 12, 16)),
    goal('past', title: 'Past', deadline: DateTime(2026, 12, 15)),
    goal(
      'done',
      title: 'Done',
      deadline: DateTime(2026, 12, 20),
      status: GoalStatus.done,
    ),
    goal(
      'arch',
      projectId: 'p3',
      title: 'Hidden',
      deadline: DateTime(2026, 12, 30),
    ),
    goal('more', title: 'Fourth', deadline: DateTime(2027, 6, 1)),
  ],
);

WidgetSnapshot snapshot(
  List<WidgetCountdown> countdowns, {
  bool signedIn = true,
}) => buildWidgetSnapshot(
  signedIn: signedIn,
  today: today,
  dueToday: const [],
  log: const CompletionLog.empty(),
  countdowns: countdowns,
  now: now,
);

void main() {
  test('active goals with a date today or later, soonest first, at most 3', () {
    final c = buildWidgetCountdowns(data(), today);
    expect(c.map((x) => (x.goalId, x.daysLeft, x.text)), [
      ('today', 0, 'Due today'),
      ('exam', 37, '37 days left'),
      ('late', 75, '75 days left'),
    ]);
    expect(c[1].title, 'Exam');
    expect(c[1].project, 'Study');
    expect(c[1].deadline, '2027-01-22');
    expect(c[1].color, projectColor('p1').toARGB32());
    expect(c[1].uri, 'perseveo://projects/p1/goals/exam');
    expect(buildWidgetCountdowns(null, today), isEmpty);
  });

  test('snapshot v4 writes them; they round-trip; signed out has none', () {
    final s = snapshot(buildWidgetCountdowns(data(), today));
    final json = jsonDecode(s.encode()) as Map<String, dynamic>;
    expect(json['version'], 5);
    expect((json['countdowns'] as List)[1], {
      'goalId': 'exam',
      'projectId': 'p1',
      'title': 'Exam',
      'project': 'Study',
      'color': projectColor('p1').toARGB32(),
      'colorHex': (json['countdowns'] as List)[1]['colorHex'],
      'deadline': '2027-01-22',
      'daysLeft': 37,
      'text': '37 days left',
      'uri': 'perseveo://projects/p1/goals/exam',
    });
    final back = WidgetSnapshot.tryDecode(s.encode())!;
    expect(back.sameContentAs(s), isTrue);
    expect(back.countdowns.map((c) => c.goalId), ['today', 'exam', 'late']);

    final out = snapshot(buildWidgetCountdowns(data(), today), signedIn: false);
    expect(out.countdowns, isEmpty);
  });

  test('an older snapshot (no countdowns) decodes with none; rolling over '
      'keeps them (natives recompute the days)', () {
    final v3 = snapshot(const []).toJson()
      ..remove('countdowns')
      ..['version'] = 3;
    final back = WidgetSnapshot.tryDecode(jsonEncode(v3))!;
    expect(back.version, 3);
    expect(back.countdowns, isEmpty);

    final s = snapshot(buildWidgetCountdowns(data(), today));
    expect(s.rolledOverTo('2026-12-17').countdowns, s.countdowns);
    expect(s.copyWith(habits: const []).countdowns, s.countdowns);
  });

  test('a countdown change refreshes the Focus widget, not the habit ones', () {
    final a = snapshot(const []);
    final b = snapshot(buildWidgetCountdowns(data(), today));
    expect(a.sameContentExceptFocusAs(b), isTrue);
    expect(a.sameFocusAs(b), isFalse);
  });

  test('the countdown link opens the goal screen (widget_tap)', () {
    final uri = Uri.parse(WidgetConstants.goalUri('p1', 'exam'));
    expect(
      widgetDeepLinkLocation(uri),
      AppRoutes.goalEditor('p1', 'exam', from: AppRoutes.goalFromWidget),
    );
    expect(widgetDeepLinkLocation(uri), '/projects/p1/goals/exam?from=widget');
    // The project link is unchanged.
    expect(
      widgetDeepLinkLocation(Uri.parse('perseveo://projects/p1')),
      '/projects/p1',
    );
  });
}
