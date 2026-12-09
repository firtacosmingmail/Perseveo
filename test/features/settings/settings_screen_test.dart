import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/focus/data/focus_local_store.dart';
import 'package:habit_quest/features/focus/domain/focus_phases.dart';
import 'package:habit_quest/features/focus/focus_providers.dart';
import 'package:habit_quest/features/focus/silence/focus_dnd.dart';
import 'package:habit_quest/features/notifications/notifications_providers.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/projects/notifications/project_notification_settings.dart';
import 'package:habit_quest/features/projects/notifications/project_notifications_providers.dart';

import '../../helpers/test_app.dart';

void main() {
  Finder key(String k) => find.byKey(ValueKey(k));

  testWidgets('three toggles, default on, stored locally', (tester) async {
    tester.view.physicalSize = const Size(420, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = ProjectNotificationSettingsStore(MemoryStringStore());
    final changes = <ProjectNotificationSettings>[];
    store.changes.listen(changes.add);

    await pumpHabitQuestApp(
      tester,
      initialLocation: '/profile/settings',
      overrides: [
        projectNotificationSettingsStoreProvider.overrideWithValue(store),
      ],
    );

    expect(find.text('Settings'), findsOneWidget);
    for (final k in [
      'settings-work-splits',
      'settings-deadlines',
      'settings-task-deliveries',
    ]) {
      expect(tester.widget<SwitchListTile>(key(k)).value, isTrue);
    }

    await tester.tap(key('settings-deadlines'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(key('settings-deadlines')).value,
      isFalse,
    );
    expect(
      store.value,
      ProjectNotificationSettings.allOn.copyWith(deadlines: false),
    );
    expect(changes, hasLength(1));
  });

  testWidgets('reached from Profile', (tester) async {
    tester.view.physicalSize = const Size(420, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpHabitQuestApp(tester, initialLocation: '/profile');
    await tester.scrollUntilVisible(key('profile-settings'), 200);
    await tester.tap(key('profile-settings'));
    await tester.pumpAndSettle();
    expect(key('settings-work-splits'), findsOneWidget);
  });

  group('focus timer flag', () {
    Future<ProjectNotificationSettingsStore> pump(
      WidgetTester tester, {
      required FeatureFlags flags,
      FakeNotificationScheduler? scheduler,
    }) async {
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = ProjectNotificationSettingsStore(MemoryStringStore());
      await pumpHabitQuestApp(
        tester,
        initialLocation: '/profile/settings',
        overrides: [
          projectNotificationSettingsStoreProvider.overrideWithValue(store),
          featureFlagsProvider.overrideWithValue(flags),
          notificationSchedulerProvider.overrideWithValue(
            scheduler ?? FakeNotificationScheduler(),
          ),
        ],
      );
      return store;
    }

    testWidgets('off: no lead toggle and no exact-alarm row', (tester) async {
      await pump(
        tester,
        flags: FeatureFlags.off,
        scheduler: FakeNotificationScheduler(exactAlarmsAllowed: false),
      );
      expect(key('settings-work-split-leads'), findsNothing);
      expect(key('settings-exact-alarms-warning'), findsNothing);
      expect(key('settings-work-splits'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('on: the lead toggle, default on, saved locally', (
      tester,
    ) async {
      final store = await pump(tester, flags: FeatureFlags.all);
      expect(
        tester.widget<SwitchListTile>(key('settings-work-split-leads')).value,
        isTrue,
      );
      await tester.tap(key('settings-work-split-leads'));
      await tester.pumpAndSettle();
      expect(store.value.workSplitLeads, isFalse);
      expect(store.value.workSplits, isTrue);
      // Exact alarms do not apply (iOS / not Android): no warning.
      expect(key('settings-exact-alarms-warning'), findsNothing);
    });

    testWidgets('Android without "Alarms & reminders": a warning row that '
        'asks for it, gone once granted', (tester) async {
      final scheduler = FakeNotificationScheduler(exactAlarmsAllowed: false)
        ..exactAlarmsAfterRequest = true;
      await pump(tester, flags: FeatureFlags.all, scheduler: scheduler);
      expect(key('settings-exact-alarms-warning'), findsOneWidget);
      await tester.tap(key('settings-exact-alarms-allow'));
      await tester.pumpAndSettle();
      expect(scheduler.exactAlarmRequests, 1);
      expect(key('settings-exact-alarms-warning'), findsNothing);
    });

    testWidgets('no warning when both session reminders are off', (
      tester,
    ) async {
      final store = await pump(
        tester,
        flags: FeatureFlags.all,
        scheduler: FakeNotificationScheduler(exactAlarmsAllowed: false),
      );
      expect(key('settings-exact-alarms-warning'), findsOneWidget);
      await tester.tap(key('settings-work-splits'));
      await tester.pumpAndSettle();
      expect(key('settings-exact-alarms-warning'), findsOneWidget);
      await tester.tap(key('settings-work-split-leads'));
      await tester.pumpAndSettle();
      expect(store.value.workSplits || store.value.workSplitLeads, isFalse);
      expect(key('settings-exact-alarms-warning'), findsNothing);
    });
  });

  group('Focus timer lengths', () {
    Future<FocusLocalStore> pump(
      WidgetTester tester, {
      FeatureFlags flags = FeatureFlags.all,
    }) async {
      tester.view.physicalSize = const Size(420, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = FocusLocalStore(MemoryStringStore());
      await pumpHabitQuestApp(
        tester,
        initialLocation: '/profile/settings',
        overrides: [
          featureFlagsProvider.overrideWithValue(flags),
          focusLocalStoreProvider.overrideWithValue(store),
        ],
      );
      return store;
    }

    String value(WidgetTester tester, String k) =>
        tester.widget<Text>(key(k)).data!;

    testWidgets('defaults 50 / 10; steps of 5 stored locally', (tester) async {
      final store = await pump(tester);
      expect(value(tester, 'settings-focus-work-value'), '50 min');
      expect(value(tester, 'settings-focus-break-value'), '10 min');

      await tester.tap(key('settings-focus-work-minus'));
      await tester.pumpAndSettle();
      await tester.tap(key('settings-focus-break-plus'));
      await tester.pumpAndSettle();
      expect(value(tester, 'settings-focus-work-value'), '45 min');
      expect(value(tester, 'settings-focus-break-value'), '15 min');
      expect(
        store.settings,
        const FocusTimerSettings(workMinutes: 45, breakMinutes: 15),
      );
    });

    testWidgets('break down to 0 means no breaks; the ends are disabled', (
      tester,
    ) async {
      final store = await pump(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tap(key('settings-focus-break-minus'));
        await tester.pumpAndSettle();
      }
      expect(value(tester, 'settings-focus-break-value'), 'No breaks');
      expect(store.settings.hasBreaks, isFalse);
      expect(
        tester.widget<IconButton>(key('settings-focus-break-minus')).onPressed,
        isNull,
      );
      expect(find.text('A block runs as one stretch of work.'), findsOneWidget);
    });

    testWidgets('hidden with the focus timer flag off', (tester) async {
      await pump(tester, flags: FeatureFlags.off);
      expect(key('settings-focus-work'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('Silence my phone during focus', () {
    Future<FocusLocalStore> pump(
      WidgetTester tester, {
      required FocusSilencePlatform platform,
      required FakeFocusDnd dnd,
    }) async {
      tester.view.physicalSize = const Size(420, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = FocusLocalStore(MemoryStringStore());
      await pumpHabitQuestApp(
        tester,
        initialLocation: '/profile/settings',
        overrides: [
          featureFlagsProvider.overrideWithValue(FeatureFlags.all),
          focusLocalStoreProvider.overrideWithValue(store),
          focusSilencePlatformProvider.overrideWithValue(platform),
          focusDndProvider.overrideWithValue(dnd),
        ],
      );
      return store;
    }

    bool switchValue(WidgetTester tester) =>
        tester.widget<SwitchListTile>(key('settings-focus-silence')).value;

    testWidgets('Android with access: off by default, turns on, stored '
        'locally, no warning', (tester) async {
      final dnd = FakeFocusDnd(access: true);
      final store = await pump(
        tester,
        platform: FocusSilencePlatform.android,
        dnd: dnd,
      );
      expect(switchValue(tester), isFalse);
      expect(find.text('Silence my phone during focus'), findsOneWidget);
      await tester.tap(key('settings-focus-silence'));
      await tester.pumpAndSettle();
      expect(switchValue(tester), isTrue);
      expect(store.silencePhone, isTrue);
      expect(key('focus-silence-access-dialog'), findsNothing);
      expect(key('settings-focus-silence-warning'), findsNothing);

      await tester.tap(key('settings-focus-silence'));
      await tester.pumpAndSettle();
      expect(store.silencePhone, isFalse);
    });

    testWidgets('Android without access: one dialog, then the system screen; '
        'a warning row while access is missing', (tester) async {
      final dnd = FakeFocusDnd(access: false);
      final store = await pump(
        tester,
        platform: FocusSilencePlatform.android,
        dnd: dnd,
      );
      await tester.tap(key('settings-focus-silence'));
      await tester.pumpAndSettle();
      expect(key('focus-silence-access-dialog'), findsOneWidget);
      await tester.tap(key('focus-silence-open-settings'));
      await tester.pumpAndSettle();
      expect(dnd.calls, contains('openAccessSettings'));
      expect(store.silencePhone, isTrue);
      expect(key('settings-focus-silence-warning'), findsOneWidget);

      // The row opens the system screen again; once granted it goes away.
      dnd.access = true;
      await tester.tap(key('settings-focus-silence-allow'));
      await tester.pumpAndSettle();
      expect(dnd.calls.where((c) => c == 'openAccessSettings'), hasLength(2));
      expect(key('settings-focus-silence-warning'), findsNothing);
    });

    testWidgets('Android without access, "Not now": stays off', (tester) async {
      final dnd = FakeFocusDnd(access: false);
      final store = await pump(
        tester,
        platform: FocusSilencePlatform.android,
        dnd: dnd,
      );
      await tester.tap(key('settings-focus-silence'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(store.silencePhone, isFalse);
      expect(switchValue(tester), isFalse);
      expect(dnd.calls, isNot(contains('openAccessSettings')));
      expect(key('settings-focus-silence-warning'), findsNothing);
    });

    testWidgets('iOS: turning it on shows the Shortcuts guide, honest about '
        'the limit, with "Open Shortcuts"', (tester) async {
      final dnd = FakeFocusDnd(access: null);
      final store = await pump(
        tester,
        platform: FocusSilencePlatform.ios,
        dnd: dnd,
      );
      expect(key('settings-focus-silence-guide'), findsNothing);
      await tester.tap(key('settings-focus-silence'));
      await tester.pumpAndSettle();
      expect(store.silencePhone, isTrue);
      expect(key('focus-shortcuts-guide'), findsOneWidget);
      expect(
        find.textContaining('Perseveo can’t do it by itself'),
        findsOneWidget,
      );
      expect(find.textContaining('“Start focus”'), findsOneWidget);
      expect(find.textContaining('“End focus”'), findsOneWidget);
      await tester.tap(key('focus-shortcuts-open'));
      await tester.pumpAndSettle();
      expect(dnd.calls, contains('openShortcuts'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(key('focus-shortcuts-guide'), findsNothing);

      // No Android warning on iOS; a row reopens the guide.
      expect(key('settings-focus-silence-warning'), findsNothing);
      await tester.tap(key('settings-focus-silence-guide'));
      await tester.pumpAndSettle();
      expect(key('focus-shortcuts-guide'), findsOneWidget);
    });

    testWidgets('web: hidden', (tester) async {
      await pump(
        tester,
        platform: FocusSilencePlatform.unsupported,
        dnd: FakeFocusDnd(),
      );
      expect(key('settings-focus-work'), findsOneWidget);
      expect(key('settings-focus-silence'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
