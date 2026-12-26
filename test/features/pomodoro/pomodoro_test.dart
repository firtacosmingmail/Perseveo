import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/router/app_routes.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/pomodoro/pomodoro_screen.dart';
import 'package:habit_quest/features/pomodoro/pomodoro_service.dart';
import 'package:habit_quest/features/pomodoro/pomodoro_timer.dart';
import 'package:habit_quest/features/pomodoro/widget_events.dart';
import 'package:habit_quest/features/widgets_bridge/widget_bridge.dart';
import 'package:habit_quest/features/widgets_bridge/widget_constants.dart';
import 'package:habit_quest/features/widgets_bridge/widget_links.dart';
import 'package:habit_quest/features/widgets_bridge/widget_store.dart';

class _FakeNative implements PomodoroNative {
  int cancels = 0;

  @override
  Future<void> cancelDoneReminder() async => cancels++;
}

final _start = DateTime.utc(2026, 12, 26, 9);

PomodoroTimer _timer({int minutes = 50, bool recorded = false}) =>
    PomodoroTimer(
      startedAtMs: _start.millisecondsSinceEpoch,
      lengthSeconds: minutes * 60,
      finishedRecorded: recorded,
    );

void main() {
  group('PomodoroTimer', () {
    test('counts down from the stored timestamps', () {
      final t = _timer();
      expect(t.statusAt(_start), PomodoroStatus.running);
      expect(t.remainingAt(_start), const Duration(minutes: 50));
      final later = _start.add(const Duration(minutes: 12, seconds: 30));
      expect(formatPomodoro(t.remainingAt(later)), '37:30');
      expect(
        t.statusAt(_start.add(const Duration(minutes: 50))),
        PomodoroStatus.done,
      );
      expect(
        t.remainingAt(_start.add(const Duration(hours: 2))),
        Duration.zero,
      );
      // Clock moved back: never more than the length.
      expect(
        t.remainingAt(_start.subtract(const Duration(hours: 1))),
        const Duration(minutes: 50),
      );
      expect(formatPomodoro(const Duration(minutes: 90)), '1:30:00');
    });

    test('round-trips; unreadable or missing is idle', () {
      final t = _timer(minutes: 25, recorded: true);
      expect(PomodoroTimer.tryDecode(t.encode()), t);
      expect(PomodoroTimer.tryDecode(null), isNull);
      expect(PomodoroTimer.tryDecode('nope'), isNull);
      expect(PomodoroTimer.tryDecode('{"startedAtMs": 1}'), isNull);
      expect(
        PomodoroTimer.tryDecode('{"startedAtMs": 1, "lengthSeconds": 0}'),
        isNull,
      );
    });
  });

  group('widget events → analytics', () {
    test('sends the queued events once, then clears them', () async {
      final store = MemoryWidgetStore({
        WidgetConstants.widgetEventsKey: jsonEncode([
          {'type': 'pomodoro_started', 'minutes': 50, 'at': 1},
          {'type': 'pomodoro_finished', 'at': 2},
          {'type': 'unknown'},
        ]),
      });
      final analytics = FakeAnalytics();
      expect(await drainWidgetEvents(store, analytics, now: _start), 2);
      expect(analytics.log, [
        'pomodoro_widget_started {minutes: 50}',
        'pomodoro_widget_finished',
      ]);
      expect(store.data.containsKey(WidgetConstants.widgetEventsKey), isFalse);
      expect(await drainWidgetEvents(store, analytics, now: _start), 0);
    });

    test('a Pomodoro that ended unseen counts as finished once', () async {
      final store = MemoryWidgetStore({
        WidgetConstants.pomodoroKey: _timer().encode(),
      });
      final analytics = FakeAnalytics();
      final after = _start.add(const Duration(hours: 1));
      await drainWidgetEvents(store, analytics, now: _start);
      expect(analytics.names, isEmpty, reason: 'still running');
      await drainWidgetEvents(store, analytics, now: after);
      await drainWidgetEvents(store, analytics, now: after);
      expect(analytics.names, ['pomodoro_widget_finished']);
      expect(
        PomodoroTimer.tryDecode(
          store.data[WidgetConstants.pomodoroKey],
        )!.finishedRecorded,
        isTrue,
      );
    });
  });

  group('links', () {
    test('perseveo://pomodoro opens the in-app view', () {
      expect(
        widgetDeepLinkLocation(Uri.parse('perseveo://pomodoro')),
        AppRoutes.pomodoro,
      );
    });

    test('a locked widget opens /plus naming its kind', () {
      expect(
        widgetDeepLinkLocation(
          Uri.parse(WidgetConstants.lockedWidgetUri('pomodoro')),
        ),
        '/plus?from=link&widget=pomodoro',
      );
      // Unknown kinds are dropped.
      expect(
        widgetDeepLinkLocation(Uri.parse('perseveo://plus?widget=x')),
        '/plus?from=link',
      );
    });
  });

  group('in-app view', () {
    late MemoryWidgetStore store;
    late _FakeNative native;
    late FakeAnalytics analytics;
    late DateTime now;

    Future<void> pumpScreen(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            widgetStoreProvider.overrideWithValue(store),
            pomodoroNativeProvider.overrideWithValue(native),
            analyticsProvider.overrideWithValue(analytics),
            clockProvider.overrideWithValue(() => now),
          ],
          child: const MaterialApp(home: PomodoroScreen()),
        ),
      );
      await tester.pump();
    }

    setUp(() {
      native = _FakeNative();
      analytics = FakeAnalytics();
      now = _start.add(const Duration(minutes: 10));
    });

    String countdown(WidgetTester tester) => tester
        .widget<Text>(find.byKey(const ValueKey('pomodoro-countdown')))
        .data!;

    testWidgets('idle: nothing stored', (tester) async {
      store = MemoryWidgetStore();
      await pumpScreen(tester);
      expect(find.byKey(const ValueKey('pomodoro-idle')), findsOneWidget);
    });

    testWidgets('shows the widget\'s running countdown with a fake clock', (
      tester,
    ) async {
      store = MemoryWidgetStore({
        WidgetConstants.pomodoroKey: _timer().encode(),
      });
      await pumpScreen(tester);
      expect(countdown(tester), '40:00');
      expect(find.text('Pomodoro · 50 min'), findsOneWidget);

      now = now.add(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 1));
      expect(countdown(tester), '38:59');

      // Reaches the end: Done, counted once.
      now = _start.add(const Duration(minutes: 50, seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Done'), findsOneWidget);
      expect(countdown(tester), '00:00');
      await tester.pump(const Duration(seconds: 1));
      expect(analytics.names, ['pomodoro_widget_finished']);
      expect(find.text('Reset'), findsOneWidget);
    });

    testWidgets('Stop clears the shared state, cancels the reminder and '
        'redraws the widget; no focus session', (tester) async {
      store = MemoryWidgetStore({
        WidgetConstants.pomodoroKey: _timer().encode(),
      });
      await pumpScreen(tester);
      await tester.tap(find.byKey(const ValueKey('pomodoro-stop')));
      await tester.pump();
      await tester.pump();
      expect(store.data.containsKey(WidgetConstants.pomodoroKey), isFalse);
      expect(native.cancels, 1);
      expect(store.pomodoroRefreshCount, 1);
      expect(find.byKey(const ValueKey('pomodoro-idle')), findsOneWidget);
      // Stopped early: not finished.
      expect(analytics.names, isEmpty);
    });
  });
}
