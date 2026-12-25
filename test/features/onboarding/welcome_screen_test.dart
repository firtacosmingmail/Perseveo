import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/core/router/app_router.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/data/sync/sync_meta.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_check_providers.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_check_store.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_health.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/onboarding/data/onboarding_store.dart';
import 'package:habit_quest/features/onboarding/domain/onboarding_options.dart';
import 'package:habit_quest/features/onboarding/models/onboarding_draft.dart';
import 'package:habit_quest/features/onboarding/onboarding_providers.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/domain/project_palette.dart';
import 'package:habit_quest/features/projects/models/clock_time.dart';
import 'package:habit_quest/features/projects/models/project.dart';
import 'package:habit_quest/features/projects/models/time_block.dart';
import 'package:habit_quest/features/projects/notifications/project_notification_settings.dart';
import 'package:habit_quest/features/projects/notifications/project_notifications_controller.dart';
import 'package:habit_quest/features/projects/notifications/project_notifications_providers.dart';
import 'package:habit_quest/features/sync/sync_providers.dart';

import '../../helpers/test_app.dart';

/// Tuesday 1 Dec 2026, 07:00.
final _now = DateTime(2026, 12, 1, 7);
DateTime _clock() => _now;

const _onboardingOn = FeatureFlags(onboarding: true, focusTimer: true);

void main() {
  late OnboardingStore store;
  late StringStore raw;
  late FakeNotificationScheduler scheduler;
  late FakeAnalytics analytics;
  late FakeReminderHealth probe;
  late ReminderCheckStore reminderStore;

  setUp(() {
    raw = MemoryStringStore();
    store = OnboardingStore(raw);
    scheduler = FakeNotificationScheduler();
    analytics = FakeAnalytics();
    probe = FakeReminderHealth();
    reminderStore = ReminderCheckStore(MemoryStringStore());
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    String location = '/welcome',
    ProjectRepository? repo,
    FeatureFlags flags = _onboardingOn,
    SyncMeta? meta,
    Size physicalSize = const Size(1080, 2800),
    double pixelRatio = 2.5,
  }) {
    tester.view.physicalSize = physicalSize;
    tester.view.devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    return pumpHabitQuestApp(
      tester,
      initialLocation: location,
      projectRepository: repo,
      clock: _clock,
      overrides: [
        featureFlagsProvider.overrideWithValue(flags),
        onboardingStoreProvider.overrideWithValue(store),
        projectNotificationSchedulerProvider.overrideWithValue(scheduler),
        analyticsProvider.overrideWithValue(analytics),
        reminderHealthProvider.overrideWithValue(probe),
        reminderCheckStoreProvider.overrideWithValue(reminderStore),
        reminderPlatformProvider.overrideWithValue(ReminderPlatform.android),
        reminderAnalyticsPlatformProvider.overrideWithValue('android'),
        if (meta != null) syncMetaProvider.overrideWithValue(meta),
      ],
    );
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.enterText(f, text);
    await tester.pumpAndSettle();
  }

  bool nextEnabled(WidgetTester tester) => tester
      .widget<FilledButton>(find.byKey(const ValueKey('welcome-next')))
      .enabled;

  bool finishEnabled(WidgetTester tester) => tester
      .widget<FilledButton>(find.byKey(const ValueKey('welcome-finish')))
      .enabled;

  String location(ProviderContainer c) =>
      c.read(routerProvider).routerDelegate.currentConfiguration.uri.path;

  ProjectRecords workBlock(Set<int> days, ClockTime s, ClockTime e) {
    final created = DateTime.utc(2026, 11, 1);
    return ProjectRecords(
      projects: [Project(id: 'work', name: 'Work', createdAt: created)],
      timeBlocks: [
        TimeBlock(
          id: 'wb',
          projectId: 'work',
          startTime: s,
          endTime: e,
          recurrence: WeeklyRecurrence(days),
          createdAt: created,
        ),
      ],
    );
  }

  testWidgets('the whole flow writes one plan through ProjectService', (
    tester,
  ) async {
    final repo = InMemoryProjectRepository();
    final c = await pumpApp(tester, repo: repo);

    // 1. What to finish.
    expect(find.text('What do you want to finish?'), findsOneWidget);
    expect(nextEnabled(tester), isFalse);
    await tap(tester, 'welcome-type-creative');
    await type(tester, 'welcome-title', 'Finish my novel');
    expect(nextEnabled(tester), isTrue);
    // The project colour: the default (the first, nothing used yet) is
    // selected; picking another keeps every chip's size.
    bool colorSelected(int i) => tester
        .widget<ChoiceChip>(find.byKey(ValueKey('welcome-color-$i')))
        .selected;
    expect(colorSelected(0), isTrue);
    final ocean = find.byKey(const ValueKey('welcome-color-4'));
    await tester.ensureVisible(ocean);
    await tester.pumpAndSettle();
    final oceanRect = tester.getRect(ocean);
    await tap(tester, 'welcome-color-4');
    expect(colorSelected(4), isTrue);
    expect(colorSelected(0), isFalse);
    expect(tester.getRect(ocean), oceanRect);
    await tap(tester, 'welcome-next');

    // 2. By when.
    expect(find.text('By when?'), findsOneWidget);
    expect(nextEnabled(tester), isFalse);
    await tap(tester, 'welcome-deadline-1m');
    await tap(tester, 'welcome-next');

    // 3. What gets in the way (fixed choices first, free text optional).
    expect(find.text('Skip'), findsOneWidget);
    await tap(tester, 'welcome-obstacle-no_time');
    await type(tester, 'welcome-obstacle-note', 'Evenings with the kids');
    await tap(tester, 'welcome-next');

    // 4. What would help: shorter sessions → 25 minutes by default.
    // Chips keep their size when selected (no jumping list).
    final help = find.byKey(const ValueKey('welcome-help-shorter_blocks'));
    final before = tester.getRect(help);
    final nextChip = tester.getRect(
      find.byKey(const ValueKey('welcome-help-small_steps')),
    );
    await tap(tester, 'welcome-help-shorter_blocks');
    expect(tester.getRect(help), before);
    expect(
      tester.getRect(find.byKey(const ValueKey('welcome-help-small_steps'))),
      nextChip,
    );
    await tap(tester, 'welcome-next');

    // 5. Days (Mon/Wed/Fri by default), part of the day, length.
    expect(nextEnabled(tester), isFalse);
    await tap(tester, 'welcome-part-morning');
    expect(find.text('Mon, Wed, Fri 08:00–08:25'), findsOneWidget);
    await tap(tester, 'welcome-next');

    // 6. Empty steps; the creative starter tasks are only hints.
    for (var i = 0; i < 3; i++) {
      final field = tester.widget<TextField>(
        find.byKey(ValueKey('welcome-task-$i')),
      );
      expect(field.controller!.text, isEmpty);
      expect(
        field.decoration!.hintText,
        starterTaskTemplates['creative']![i],
      );
    }
    await type(tester, 'welcome-task-0', 'Write the blurb');
    await type(tester, 'welcome-task-2', 'Read it aloud');
    await tap(tester, 'welcome-task-delete-2');
    // Step 2 stays empty: it is simply not created.
    await tap(tester, 'welcome-next');

    // 7. First week, reminders, Pro.
    expect(find.byKey(const ValueKey('welcome-week')), findsOneWidget);
    expect(find.text('Write the blurb'), findsOneWidget); // "Start with"
    expect(find.byKey(const ValueKey('welcome-pro')), findsOneWidget);
    await tap(tester, 'welcome-allow-notifications');
    expect(scheduler.permissionRequests, 1);
    expect(store.permissionHandled, isTrue);
    expect(
      find.byKey(const ValueKey('welcome-notifications-on')),
      findsOneWidget,
    );
    // The test reminder went out at once; setup waits for the answer.
    expect(scheduler.pending.keys, contains(kReminderTestNotificationId));
    expect(finishEnabled(tester), isFalse);
    await tap(tester, 'reminder-test-got-it');
    expect(finishEnabled(tester), isTrue);

    await tap(tester, 'welcome-finish');

    final d = repo.getData();
    final p = d.projects.single;
    expect(p.name, 'Finish my novel');
    expect(p.colorValue, ProjectPalette.swatches[4].value);
    final g = d.goalsOf(p.id).single;
    expect(g.title, 'Finish my novel');
    expect(g.deadline, DateTime(2027, 1, 1));
    expect(
      [for (final t in d.planTasksOf(g.id)) t.title],
      ['Write the blurb'],
    );
    final b = d.timeBlocksOf(p.id).single;
    expect(
      (b.startTime, b.endTime, b.recurrence),
      (const ClockTime(8, 0), const ClockTime(8, 25), WeeklyRecurrence({1, 3, 5})),
    );
    final profile = repo.getAllGoalProfileRecords().single;
    expect(profile.goalId, g.id);
    expect(profile.goalType, 'creative');
    expect(profile.obstacles, ['no_time']);
    expect(profile.obstacleNote, 'Evenings with the kids');
    expect(profile.helps, ['shorter_blocks']);

    // Then the project screen; the draft is gone and the account is done.
    expect(location(c), '/projects/${p.id}');
    expect(store.draft('test-user'), isNull);
    expect(store.isDone('test-user'), isTrue);
    expect(
      analytics.log,
      contains('reminder_test_passed {platform: android, source: setup}'),
    );
    // The week-2 re-check counts from the end of setup.
    expect(reminderStore.recheck.setupAt, _now);
  });

  testWidgets('project colour: the next unused one by default; the choice '
      'survives leaving and is saved', (tester) async {
    // "Work" exists, with the colour derived from its id.
    final repo = InMemoryProjectRepository(
      seed: workBlock({2}, const ClockTime(9, 0), const ClockTime(10, 0)),
    );
    final c = await pumpApp(tester, repo: repo);
    final used = ProjectPalette.fallback('work').toARGB32();
    final values = [for (final s in ProjectPalette.swatches) s.value];
    final expected = values.firstWhere((v) => v != used);
    bool colorSelected(int i) => tester
        .widget<ChoiceChip>(find.byKey(ValueKey('welcome-color-$i')))
        .selected;
    expect(find.text('Project colour'), findsOneWidget);
    expect(colorSelected(values.indexOf(expected)), isTrue);
    expect(colorSelected(values.indexOf(used)), isFalse);

    // Without a choice the draft keeps none (the default is applied when
    // the project is made); a choice is kept in the draft.
    expect(c.read(onboardingDraftProvider).projectColor, isNull);
    await tap(tester, 'welcome-color-10');
    expect(c.read(onboardingDraftProvider).projectColor, values[10]);
    expect(store.draft('test-user')!.projectColor, values[10]);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('the colour row lays out on a small phone '
        '(${dark ? 'dark' : 'light'})', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(
        tester,
        physicalSize: const Size(320, 568),
        pixelRatio: 1,
      );
      final last = find.byKey(
        ValueKey('welcome-color-${ProjectPalette.swatches.length - 1}'),
      );
      await tester.scrollUntilVisible(
        last,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final rect = tester.getRect(last);
      expect(rect.right, lessThanOrEqualTo(320));
      await tester.tap(last);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(last).selected, isTrue);
    });
  }

  testWidgets('the wizard project gets the default colour when none was '
      'picked', (tester) async {
    final repo = InMemoryProjectRepository();
    store.saveDraft(
      'test-user',
      OnboardingDraft(
        step: OnboardingDraft.lastStep,
        goalTitle: 'Run a 10k',
        deadline: DateTime(2027, 3, 1),
        weekdays: const {1, 3},
        partOfDay: PartOfDay.evening,
        tasks: const ['Buy shoes'],
      ),
    );
    await pumpApp(tester, repo: repo);
    await tap(tester, 'welcome-allow-notifications');
    await tap(tester, 'reminder-test-got-it');
    await tap(tester, 'welcome-finish');
    expect(
      repo.getData().projects.single.colorValue,
      ProjectPalette.swatches.first.value,
    );
  });

  group('reminder check on the last step', () {
    Future<void> atLastStep(WidgetTester tester) async {
      store.saveDraft(
        'test-user',
        OnboardingDraft(
          step: OnboardingDraft.lastStep,
          goalTitle: 'Run a 10k',
          deadline: DateTime(2027, 3, 1),
          weekdays: const {1, 3},
          partOfDay: PartOfDay.evening,
          tasks: const ['Buy shoes'],
        ),
      );
      await pumpApp(tester);
      expect(find.byKey(const ValueKey('welcome-week')), findsOneWidget);
    }

    List<String> reminderEvents() => [
      for (final e in analytics.log)
        if (e.startsWith('reminder_test')) e,
    ];

    testWidgets('setup cannot finish before the test is answered; '
        '"I got it" lets it finish', (tester) async {
      await atLastStep(tester);
      expect(finishEnabled(tester), isFalse);
      expect(
        find.byKey(const ValueKey('welcome-reminder-gate')),
        findsOneWidget,
      );

      await tap(tester, 'welcome-allow-notifications');
      expect(find.byKey(const ValueKey('reminder-test-sent')), findsOneWidget);
      expect(scheduler.pending.keys, [kReminderTestNotificationId]);
      expect(finishEnabled(tester), isFalse);

      await tap(tester, 'reminder-test-got-it');
      expect(find.byKey(const ValueKey('reminder-test-passed')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('welcome-reminder-gate')),
        findsNothing,
      );
      expect(finishEnabled(tester), isTrue);
      expect(reminderEvents(), [
        'reminder_test_passed {platform: android, source: setup}',
      ]);
    });

    testWidgets('"It didn\'t arrive" shows the Android fix guide and '
        '"Send another test"', (tester) async {
      probe
        ..enabled = false
        ..ignoringBattery = false
        ..samsung = true;
      scheduler.exactAlarmsAllowed = false;
      await atLastStep(tester);
      await tap(tester, 'welcome-allow-notifications');
      await tap(tester, 'reminder-test-failed');

      expect(find.byKey(const ValueKey('reminder-fix-guide')), findsOneWidget);
      for (final k in [
        'reminder-fix-notifications',
        'reminder-fix-exact-alarms',
        'reminder-fix-battery',
        'reminder-fix-dnd',
      ]) {
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
      expect(find.textContaining('Sleeping apps'), findsOneWidget);
      expect(finishEnabled(tester), isFalse);

      // The system screens.
      for (final label in [
        'Open battery settings',
        'Open Do Not Disturb',
        'Open notification settings',
        'Allow',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(probe.opened, ['battery', 'dnd', 'notifications']);
      expect(scheduler.exactAlarmRequests, 1);

      final sends = scheduler.calls.where((c) => c == 'schedule:1').length;
      await tap(tester, 'reminder-test-again');
      expect(
        scheduler.calls.where((c) => c == 'schedule:1').length,
        sends + 1,
      );
      expect(find.byKey(const ValueKey('reminder-test-sent')), findsOneWidget);
      await tap(tester, 'reminder-test-got-it');
      expect(finishEnabled(tester), isTrue);
      expect(reminderEvents(), [
        'reminder_test_failed {platform: android, source: setup}',
        'reminder_test_passed {platform: android, source: setup}',
      ]);
    });

    testWidgets('"Skip this check" lets setup finish', (tester) async {
      await atLastStep(tester);
      await tap(tester, 'welcome-allow-notifications');
      await tap(tester, 'reminder-test-skip');
      expect(
        find.byKey(const ValueKey('reminder-test-skipped')),
        findsOneWidget,
      );
      expect(finishEnabled(tester), isTrue);
      expect(reminderEvents(), [
        'reminder_test_skipped {platform: android, source: setup}',
      ]);
    });

    testWidgets('a refused permission still sends the test (it leads to '
        'the guide)', (tester) async {
      scheduler.grantPermission = false;
      await atLastStep(tester);
      await tap(tester, 'welcome-allow-notifications');
      expect(find.byKey(const ValueKey('reminder-test-sent')), findsOneWidget);
      expect(finishEnabled(tester), isFalse);
    });

    testWidgets('"Not now" for reminders skips the check', (tester) async {
      await atLastStep(tester);
      await tap(tester, 'welcome-skip-notifications');
      expect(
        find.byKey(const ValueKey('welcome-notifications-off')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('reminder-test')), findsNothing);
      expect(finishEnabled(tester), isTrue);
      expect(reminderEvents(), [
        'reminder_test_skipped {platform: android, source: setup}',
      ]);
    });
  });

  testWidgets('leaving mid-wizard loses nothing: it resumes where it was', (
    tester,
  ) async {
    await pumpApp(tester);
    await tap(tester, 'welcome-type-learning');
    await type(tester, 'welcome-title', 'Pass the exam');
    await tap(tester, 'welcome-next');
    await tap(tester, 'welcome-deadline-3m');
    await tap(tester, 'welcome-next');
    await tap(tester, 'welcome-obstacle-tired');

    // Saved after every change.
    final saved = store.draft('test-user')!;
    expect(saved.step, 2);
    expect(saved.goalTitle, 'Pass the exam');
    expect(saved.obstacles, ['tired']);

    // The app is killed and started again on the same storage.
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester);
    expect(find.text('What usually gets in the way?'), findsOneWidget);
    expect(
      tester
          .widget<FilterChip>(
            find.byKey(const ValueKey('welcome-obstacle-tired')),
          )
          .selected,
      isTrue,
    );
    await tap(tester, 'welcome-back');
    await tap(tester, 'welcome-back');
    expect(find.text('Pass the exam'), findsOneWidget);
  });

  testWidgets('an overlap is a calm warning: Next stays on and the block '
      'is created', (tester) async {
    store.saveDraft(
      'test-user',
      OnboardingDraft(
        step: 4,
        goalTitle: 'Run a 10k',
        deadline: DateTime(2027, 3, 1),
        weekdays: const {1, 2},
      ),
    );
    final repo = InMemoryProjectRepository(
      seed: workBlock({2}, const ClockTime(6, 0), const ClockTime(12, 0)),
    );
    await pumpApp(tester, repo: repo);

    // Tuesday 08:00 clashes with "Work": named with its times, kept as is.
    await tap(tester, 'welcome-part-morning');
    expect(find.byKey(const ValueKey('welcome-clash')), findsOneWidget);
    expect(find.textContaining('"Work", Tue 06:00–12:00'), findsOneWidget);
    expect(find.text('Mon, Tue 08:00–08:45'), findsOneWidget);
    expect(nextEnabled(tester), isTrue);

    // Evenings are free: no warning.
    await tap(tester, 'welcome-part-evening');
    expect(find.byKey(const ValueKey('welcome-clash')), findsNothing);
    expect(find.text('Mon, Tue 19:00–19:45'), findsOneWidget);

    // Back to the clash, then through to the end: Finish works.
    await tap(tester, 'welcome-part-morning');
    await tap(tester, 'welcome-next'); // First steps.
    await tap(tester, 'welcome-next'); // First week.
    await tap(tester, 'welcome-skip-notifications');
    expect(finishEnabled(tester), isTrue);
    await tap(tester, 'welcome-finish');

    final mine = repo
        .getData()
        .timeBlocks
        .where((b) => b.projectId != 'work')
        .single;
    expect(
      (mine.startTime, mine.endTime, mine.recurrence),
      (const ClockTime(8, 0), const ClockTime(8, 45), WeeklyRecurrence({1, 2})),
    );
    expect(repo.getData().timeBlocks, hasLength(2));
  });

  group('start and end time', () {
    OnboardingDraft atTimeStep(Set<int> days) => OnboardingDraft(
      step: 4,
      goalTitle: 'Run a 10k',
      deadline: DateTime(2027, 3, 1),
      weekdays: days,
    );

    String startLabel(WidgetTester tester) => [
      tester
          .widget<Text>(find.byKey(const ValueKey('welcome-start-time-label')))
          .data!,
      tester
          .widget<Text>(find.byKey(const ValueKey('welcome-end-time-label')))
          .data!,
    ].join('  ');

    bool lengthSelected(WidgetTester tester, int m) => tester
        .widget<ChoiceChip>(find.byKey(ValueKey('welcome-length-$m')))
        .selected;

    /// Opens the [which] ('start' / 'end') time picker and types
    /// [hour]:[minute] (24-hour).
    Future<void> pickTime(
      WidgetTester tester,
      String which,
      int hour,
      int minute,
    ) async {
      await tap(tester, 'welcome-$which-time-change');
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), '$hour');
      await tester.enterText(fields.at(1), minute.toString().padLeft(2, '0'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    Future<void> pickStart(WidgetTester tester, int hour, int minute) =>
        pickTime(tester, 'start', hour, minute);

    Future<void> pickEnd(WidgetTester tester, int hour, int minute) =>
        pickTime(tester, 'end', hour, minute);

    testWidgets('Evening is a preset: changed to 20:30, the block starts '
        'at 20:30', (tester) async {
      store.saveDraft('test-user', atTimeStep({1, 2}));
      final repo = InMemoryProjectRepository();
      await pumpApp(tester, repo: repo);

      await tap(tester, 'welcome-part-evening');
      expect(startLabel(tester), 'Starts at 19:00  Ends at 19:45');
      expect(find.text('Mon, Tue 19:00–19:45'), findsOneWidget);

      await pickStart(tester, 20, 30);
      expect(startLabel(tester), 'Starts at 20:30  Ends at 21:15');
      expect(find.text('Mon, Tue 20:30–21:15'), findsOneWidget);
      expect(store.draft('test-user')!.startTime, const ClockTime(20, 30));

      // The length still applies to the edited start.
      await tap(tester, 'welcome-length-60');
      expect(find.text('Mon, Tue 20:30–21:30'), findsOneWidget);

      // Tapping a preset again goes back to its usual time.
      await tap(tester, 'welcome-part-morning');
      expect(startLabel(tester), startsWith('Starts at 08:00'));
      await tap(tester, 'welcome-part-evening');
      await pickStart(tester, 20, 30);

      await tap(tester, 'welcome-next'); // Tasks (starter tasks).
      await tap(tester, 'welcome-next'); // First week.
      await tap(tester, 'welcome-skip-notifications'); // No reminders.
      await tap(tester, 'welcome-finish');

      final b = repo.getData().timeBlocks.single;
      expect(
        (b.startTime, b.endTime, b.recurrence),
        (
          const ClockTime(20, 30),
          const ClockTime(21, 30),
          WeeklyRecurrence({1, 2}),
        ),
      );
    });

    testWidgets('a custom end time: the length chips are presets, and the '
        'block uses the chosen start and end', (tester) async {
      store.saveDraft('test-user', atTimeStep({1, 2}));
      final repo = InMemoryProjectRepository();
      await pumpApp(tester, repo: repo);

      await tap(tester, 'welcome-part-evening');
      expect(lengthSelected(tester, 45), isTrue);

      // A custom end: 19:00–20:10 (no preset length matches).
      await pickEnd(tester, 20, 10);
      expect(startLabel(tester), 'Starts at 19:00  Ends at 20:10');
      expect(find.text('Mon, Tue 19:00–20:10'), findsOneWidget);
      for (final m in sessionLengths) {
        expect(lengthSelected(tester, m), isFalse, reason: '$m');
      }
      expect(store.draft('test-user')!.endTime, const ClockTime(20, 10));

      // An end matching a preset selects that chip.
      await pickEnd(tester, 20, 0);
      expect(lengthSelected(tester, 60), isTrue);

      // A chip fills in the end from the start.
      await tap(tester, 'welcome-length-90');
      expect(startLabel(tester), 'Starts at 19:00  Ends at 20:30');
      expect(store.draft('test-user')!.endTime, isNull);

      // A custom end again, then a new start: the end is kept.
      await pickEnd(tester, 21, 15);
      await pickStart(tester, 20, 0);
      expect(find.text('Mon, Tue 20:00–21:15'), findsOneWidget);

      await tap(tester, 'welcome-next'); // First steps.
      await tap(tester, 'welcome-next'); // First week.
      expect(find.text('20:00–21:15'), findsWidgets);
      await tap(tester, 'welcome-skip-notifications');
      await tap(tester, 'welcome-finish');

      final b = repo.getData().timeBlocks.single;
      expect(
        (b.startTime, b.endTime, b.recurrence),
        (
          const ClockTime(20, 0),
          const ClockTime(21, 15),
          WeeklyRecurrence({1, 2}),
        ),
      );
    });

    testWidgets('an end before the start (past midnight) is refused with '
        'a clear message', (tester) async {
      store.saveDraft('test-user', atTimeStep({1}));
      await pumpApp(tester);
      await pickStart(tester, 23, 0);
      await pickEnd(tester, 0, 30);
      expect(find.byKey(const ValueKey('welcome-too-late')), findsOneWidget);
      expect(find.text('End before start'), findsOneWidget);
      expect(find.textContaining('end at 23:59'), findsOneWidget);
      expect(nextEnabled(tester), isFalse);

      await pickEnd(tester, 23, 59);
      expect(find.byKey(const ValueKey('welcome-too-late')), findsNothing);
      expect(find.text('Mon 23:00–23:59'), findsOneWidget);
      expect(nextEnabled(tester), isTrue);
    });

    testWidgets('a time that runs past midnight is refused', (tester) async {
      store.saveDraft('test-user', atTimeStep({1}));
      await pumpApp(tester);
      await pickStart(tester, 23, 30);
      // The part of the day follows the picked time.
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const ValueKey('welcome-part-evening')),
            )
            .selected,
        isTrue,
      );
      expect(find.byKey(const ValueKey('welcome-too-late')), findsOneWidget);
      expect(nextEnabled(tester), isFalse);
      await pickStart(tester, 22, 0);
      expect(find.byKey(const ValueKey('welcome-too-late')), findsNothing);
      expect(find.text('Mon 22:00–22:45'), findsOneWidget);
      expect(nextEnabled(tester), isTrue);
    });
  });

  for (final dark in [false, true]) {
    testWidgets('the time and first-steps steps lay out on a small phone '
        '(${dark ? 'dark' : 'light'})', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      store.saveDraft(
        'test-user',
        OnboardingDraft(
          step: 4,
          goalType: 'health',
          goalTitle: 'Run a 10k',
          deadline: DateTime(2027, 3, 1),
          weekdays: const {1, 2},
          partOfDay: PartOfDay.morning,
          endTime: const ClockTime(7, 0),
        ),
      );
      await pumpApp(
        tester,
        physicalSize: const Size(320, 568),
        pixelRatio: 1,
        repo: InMemoryProjectRepository(
          seed: workBlock({2}, const ClockTime(6, 0), const ClockTime(12, 0)),
        ),
      );
      Future<void> scrollTo(String key) => tester.scrollUntilVisible(
        find.byKey(ValueKey(key)),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      // End before start: the message fits.
      expect(tester.takeException(), isNull);
      await scrollTo('welcome-too-late');
      expect(find.byKey(const ValueKey('welcome-too-late')), findsOneWidget);
      // A clash warning fits too.
      await tap(tester, 'welcome-length-60');
      await scrollTo('welcome-clash');
      expect(find.byKey(const ValueKey('welcome-clash')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tap(tester, 'welcome-next');
      expect(find.byKey(const ValueKey('welcome-task-0')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('first steps start empty with the template as a hint; all '
      'empty is fine (Skip) and creates no steps', (tester) async {
    store.saveDraft(
      'test-user',
      OnboardingDraft(
        step: 4,
        goalType: 'learning',
        goalTitle: 'Pass the exam',
        deadline: DateTime(2027, 3, 1),
        weekdays: const {1},
        partOfDay: PartOfDay.evening,
      ),
    );
    final repo = InMemoryProjectRepository();
    await pumpApp(tester, repo: repo);
    await tap(tester, 'welcome-next');

    expect(find.text('Your first steps'), findsOneWidget);
    final first = tester.widget<TextField>(
      find.byKey(const ValueKey('welcome-task-0')),
    );
    expect(first.controller!.text, isEmpty);
    expect(first.decoration!.hintText, starterTaskTemplates['learning']![0]);
    // The hint is shown in the empty field.
    expect(find.text(starterTaskTemplates['learning']![0]), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(nextEnabled(tester), isTrue);

    await tap(tester, 'welcome-next');
    await tap(tester, 'welcome-skip-notifications');
    await tap(tester, 'welcome-finish');
    expect(repo.getData().planTasks, isEmpty);
    expect(repo.getData().goals, hasLength(1));
  });

  group('first run', () {
    Future<SyncMeta> synced() async {
      final meta = SyncMeta(MemoryStringStore());
      await meta.setLastSyncedAt('test-user', _now);
      return meta;
    }

    testWidgets('an account without projects lands on /welcome once synced', (
      tester,
    ) async {
      final c = await pumpApp(tester, location: '/habits', meta: await synced());
      expect(location(c), '/welcome');
      expect(find.text('What do you want to finish?'), findsOneWidget);

      // "Finish later" goes to the app and keeps the draft.
      await type(tester, 'welcome-title', 'Write a song');
      await tap(tester, 'welcome-close');
      await tap(tester, 'confirm-dialog-ok');
      expect(location(c), '/projects');
      expect(store.draft('test-user')!.goalTitle, 'Write a song');
    });

    testWidgets('existing users with projects never see it', (tester) async {
      final c = await pumpApp(
        tester,
        location: '/habits',
        meta: await synced(),
        repo: InMemoryProjectRepository(
          seed: workBlock({1}, const ClockTime(8, 0), const ClockTime(9, 0)),
        ),
      );
      expect(location(c), '/habits');
    });

    testWidgets('not before the first sync, nor with the flag off', (
      tester,
    ) async {
      var c = await pumpApp(tester, location: '/habits');
      expect(location(c), '/habits');
      await tester.pumpWidget(const SizedBox());
      c = await pumpApp(
        tester,
        location: '/habits',
        meta: await synced(),
        flags: FeatureFlags.off,
      );
      expect(location(c), '/habits');
    });
  });

  testWidgets('"New project" offers the guided setup first', (tester) async {
    final c = await pumpApp(tester, location: '/projects');
    await tap(tester, 'empty-create-project');
    expect(find.byKey(const ValueKey('new-project-guided')), findsOneWidget);
    expect(find.byKey(const ValueKey('new-project-quick')), findsOneWidget);
    await tap(tester, 'new-project-guided');
    expect(find.text('A new project, set up in a few questions.'), findsOneWidget);

    await tap(tester, 'welcome-close');
    await tap(tester, 'confirm-dialog-ok');
    expect(location(c), '/projects');

    // The name-only path still works.
    await tap(tester, 'empty-create-project');
    await tap(tester, 'new-project-quick');
    expect(find.text('Project name'), findsOneWidget);
  });

  test('reminders do not ask again once the wizard asked', () async {
    Future<int> requestsWith({required bool handled}) async {
      final s = FakeNotificationScheduler();
      final repo = InMemoryProjectRepository(
        seed: workBlock({1, 2, 3, 4, 5, 6, 7}, const ClockTime(8, 0),
            const ClockTime(9, 0)),
      );
      final controller = ProjectNotificationsController(
        scheduler: s,
        data: repo.getData,
        settings: () => ProjectNotificationSettings.allOn,
        triggers: const Stream.empty(),
        now: () => _now,
        permissionHandled: () => handled,
      );
      await controller.start();
      await controller.idle;
      expect(s.calls.any((c) => c.startsWith('schedule')), isTrue);
      return s.permissionRequests;
    }

    // Existing users keep the old path: asked when the first reminder exists.
    expect(await requestsWith(handled: false), 1);
    expect(await requestsWith(handled: true), 0);
  });

  test('the store keeps drafts per account', () async {
    await store.saveDraft('a', const OnboardingDraft(goalTitle: 'A'));
    expect(store.draft('a')!.goalTitle, 'A');
    expect(store.draft('b'), isNull);
    await raw.put('draft:b', '{not json');
    expect(store.draft('b'), isNull);
  });
}
