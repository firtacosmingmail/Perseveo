import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_events.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/analytics/analytics_consent.dart';
import 'package:habit_quest/features/focus/domain/focus_service.dart';
import 'package:habit_quest/features/notifications/notification_taps.dart';
import 'package:habit_quest/features/notifications/notifications_providers.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_check_providers.dart';
import 'package:habit_quest/features/notifications/reminder_opened.dart';

// A Monday session at 10:00; taps happen around it.
final blockStart = DateTime(2026, 1, 5, 10);

String lead() => ProjectPayload(
  projectId: 'p1',
  timeBlockId: 'b1',
  date: DateTime(2026, 1, 5),
  kind: ProjectReminderKind.lead,
  blockStart: blockStart,
).encode();

String start() =>
    sessionStartPayload('p1', 'b1', DateTime(2026, 1, 5), start: blockStart);

void main() {
  group('ProjectPayload', () {
    test('round-trips every kind', () {
      final s = blockStart.millisecondsSinceEpoch ~/ 60000;
      expect(lead(), 'project:p1|b1|2026-01-05|k=lead|s=$s');
      expect(start(), 'project:p1|b1|2026-01-05|k=start|s=$s');
      final deadline = ProjectPayload(
        projectId: 'p1',
        date: DateTime(2026, 2, 1),
        kind: ProjectReminderKind.deadline,
      ).encode();
      expect(deadline, 'project:p1||2026-02-01|k=deadline');
      final task = ProjectPayload(
        projectId: 'p1',
        date: DateTime(2026, 2, 1),
        kind: ProjectReminderKind.planTask,
      ).encode();
      expect(task, 'project:p1||2026-02-01|k=plan_task');

      for (final p in [lead(), start(), deadline, task]) {
        expect(ProjectPayload.parse(p)!.encode(), p);
      }
      final parsed = ProjectPayload.parse(lead())!;
      expect(parsed.projectId, 'p1');
      expect(parsed.timeBlockId, 'b1');
      expect(parsed.date, DateTime(2026, 1, 5));
      expect(parsed.kind, ProjectReminderKind.lead);
      expect(parsed.blockStart, blockStart);
      expect(parsed.isSessionStart, isFalse);
      expect(ProjectPayload.parse(start())!.isSessionStart, isTrue);
    });

    test('parses the old forms', () {
      final one = ProjectPayload.parse('project:p1')!;
      expect(one.projectId, 'p1');
      expect(one.isLegacy, isTrue);
      expect(one.kind, isNull);
      expect(one.isSessionStart, isFalse);

      final three = ProjectPayload.parse('project:p1|b1|2026-01-05')!;
      expect(three.kind, isNull);
      expect(three.blockStart, isNull);
      expect(three.isSessionStart, isTrue);
      expect(three.encode(), 'project:p1|b1|2026-01-05');

      // Unknown parts are ignored; not a Projects payload → null.
      expect(
        ProjectPayload.parse('project:p1|b1|2026-01-05|x=1|k=lead')!.kind,
        ProjectReminderKind.lead,
      );
      expect(ProjectPayload.parse('habit-1'), isNull);
      expect(ProjectPayload.parse(null), isNull);
    });

    test('routing is unchanged: start → Start focus, the rest → project', () {
      String? at(String p, {String? action}) => notificationTapLocation(
        NotificationTap(payload: p, actionId: action),
        focusTimer: true,
      );
      const focusStart = '/focus/start?block=b1&date=2026-01-05';
      expect(at(start()), focusStart);
      expect(at(start(), action: kStartFocusActionId), focusStart);
      expect(at('project:p1|b1|2026-01-05'), focusStart);
      expect(at(lead()), '/projects/p1');
      expect(at('project:p1||2026-02-01|k=deadline'), '/projects/p1');
      expect(at('project:p1||2026-02-01|k=plan_task'), '/projects/p1');
      expect(at('project:p1'), '/projects/p1');
    });
  });

  group('reminderOpenedOf', () {
    Map<String, Object?>? of(
      String? payload, {
      String? action,
      int? id,
      DateTime? now,
    }) {
      final r = reminderOpenedOf(
        NotificationTap(payload: payload, actionId: action, id: id),
        now: now ?? blockStart,
      );
      if (r == null) return null;
      return {
        'kind': r.kind.name,
        'action': r.action.name,
        'minutes': r.minutesFromBlockStart,
      };
    }

    test('each payload gives its kind', () {
      // 15 minutes before the start, 2.6 minutes after it (rounded).
      expect(of(lead(), now: DateTime(2026, 1, 5, 9, 45)), {
        'kind': 'lead',
        'action': 'tap',
        'minutes': -15,
      });
      expect(
        of(
          start(),
          action: kStartFocusActionId,
          now: blockStart.add(const Duration(seconds: 156)),
        ),
        {'kind': 'start', 'action': 'startFocus', 'minutes': 3},
      );
      expect(of('project:p1||2026-02-01|k=deadline')!['kind'], 'deadline');
      expect(of('project:p1||2026-02-01|k=plan_task')!['kind'], 'planTask');
      expect(of('project:p1'), {
        'kind': 'projectUnknown',
        'action': 'tap',
        'minutes': null,
      });
      expect(of('project:p1|b1|2026-01-05'), {
        'kind': 'start',
        'action': 'tap',
        'minutes': null,
      });
      expect(of('habit-1')!['kind'], 'habit');
      expect(of(kReminderTestPayload)!['kind'], 'test');
      expect(of('focus:s1', id: kFocusNotificationId)!['kind'], 'blockDone');
      expect(
        of('focus:s1', id: kFocusPhaseNotificationIdBase)!['kind'],
        'phase',
      );
      expect(of(null), isNull);
      expect(of(''), isNull);
    });
  });

  group('reminder_opened through the tap hub', () {
    late FakeAnalytics analytics;
    late ProviderContainer container;
    late DateTime now;

    ProviderContainer make({AnalyticsConsentState? consent}) {
      analytics = FakeAnalytics();
      now = DateTime(2026, 1, 5, 9, 46, 20);
      final c = ProviderContainer(
        overrides: [
          analyticsProvider.overrideWithValue(analytics),
          clockProvider.overrideWithValue(() => now),
          reminderAnalyticsPlatformProvider.overrideWithValue('ios'),
          analyticsAvailableProvider.overrideWithValue(true),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() => container = make());

    test('a tap on the lead reminder', () {
      container
          .read(notificationTapsProvider)
          .add(NotificationTap(payload: lead(), id: 7));
      expect(analytics.log, [
        'reminder_opened {platform: ios, kind: lead, action: tap, '
            'minutes_from_block_start: -14}',
      ]);
    });

    test('the Start focus action', () {
      now = DateTime(2026, 1, 5, 10, 1);
      container
          .read(notificationTapsProvider)
          .add(
            NotificationTap(payload: start(), actionId: kStartFocusActionId),
          );
      expect(analytics.last(AnalyticsEvents.reminderOpened), {
        'platform': 'ios',
        'kind': 'start',
        'action': 'start_focus',
        'minutes_from_block_start': 1,
      });
    });

    test('no ids, titles or dates in any property', () {
      final hub = container.read(notificationTapsProvider);
      for (final p in [
        lead(),
        start(),
        'project:p1||2026-02-01|k=deadline',
        'habit-secret-id',
        'focus:s1',
      ]) {
        hub.add(NotificationTap(payload: p));
      }
      for (final e in analytics.events) {
        expect(e.properties.keys, everyElement(isIn(_allowedKeys)));
        for (final v in e.properties.values) {
          expect('$v', isNot(contains('p1')));
          expect('$v', isNot(contains('secret')));
          expect('$v', isNot(contains('2026')));
        }
      }
      expect(analytics.events.map((e) => e.properties['kind']), [
        'lead',
        'start',
        'deadline',
        'habit',
        'phase',
      ]);
    });

    test('a cold-start launch counts once', () {
      final hub = container.read(notificationTapsProvider);
      final launch = NotificationTap(payload: start(), id: 3, launch: true);
      hub.add(launch);
      // The scheduler re-initialised and reported the same launch again,
      // and the platform also delivered it as a regular response.
      hub.add(launch);
      hub.add(NotificationTap(payload: start(), id: 3));
      expect(analytics.names, [AnalyticsEvents.reminderOpened]);
      expect(analytics.last(AnalyticsEvents.reminderOpened)!['kind'], 'start');

      // A later, different tap still counts.
      hub.add(NotificationTap(payload: lead(), id: 4));
      expect(analytics.names, hasLength(2));
    });

    test('opted out: nothing is sent', () {
      container.read(analyticsConsentProvider.notifier).setAllowed(false);
      analytics.setEnabled(false);
      container
          .read(notificationTapsProvider)
          .add(NotificationTap(payload: lead(), launch: true));
      expect(analytics.events, isEmpty);
    });

    test('a launch before consent is applied is sent once sending turns on, '
        'and dropped when consent ends up off', () {
      fakeAsync((async) {
        final c = make();
        analytics.setEnabled(false);
        c
            .read(notificationTapsProvider)
            .add(NotificationTap(payload: start(), launch: true));
        expect(analytics.events, isEmpty);
        // UMP: consent not required → analytics turns on.
        analytics.setEnabled(true);
        async.elapse(const Duration(seconds: 2));
        expect(analytics.names, [AnalyticsEvents.reminderOpened]);
        async.elapse(const Duration(seconds: 10));
        expect(analytics.names, hasLength(1));
      });

      fakeAsync((async) {
        final c = make();
        analytics.setEnabled(false);
        c
            .read(notificationTapsProvider)
            .add(NotificationTap(payload: start(), launch: true));
        // UMP: consent required, no answer yet → stays off: dropped.
        c
            .read(analyticsConsentProvider.notifier)
            .setRegion(ConsentRegion.required);
        async.elapse(const Duration(seconds: 2));
        analytics.setEnabled(true);
        async.elapse(const Duration(minutes: 3));
        expect(analytics.events, isEmpty);
        expect(async.periodicTimerCount, 0);
      });
    });
  });
}

const _allowedKeys = {'platform', 'kind', 'action', 'minutes_from_block_start'};
