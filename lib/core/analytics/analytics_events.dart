import 'analytics.dart';

/// Every product event name (docs/ANALYTICS.md keeps the same list).
abstract final class AnalyticsEvents {
  static const signUp = 'sign_up';
  static const signIn = 'sign_in';
  static const signOut = 'sign_out';
  static const onboardingCompleted = 'onboarding_completed';
  static const projectCreated = 'project_created';
  static const goalCreated = 'goal_created';
  static const timeBlockCreated = 'time_block_created';
  static const habitCreated = 'habit_created';
  static const focusStarted = 'focus_started';
  static const focusFinished = 'focus_finished';
  static const focusAbandoned = 'focus_abandoned';
  static const missedBlockChoice = 'missed_block_choice';
  static const planExported = 'plan_exported';
  static const accountDeleted = 'account_deleted';
  static const reminderTestPassed = 'reminder_test_passed';
  static const reminderTestFailed = 'reminder_test_failed';
  static const reminderTestSkipped = 'reminder_test_skipped';
  static const reminderRecheckWarningShown = 'reminder_recheck_warning_shown';
  static const progressViewOpened = 'progress_view_opened';
  static const shrinkOffered = 'shrink_offered';
  static const shrinkAccepted = 'shrink_accepted';
  static const checkinAnswered = 'checkin_answered';
  static const freshStartTaken = 'fresh_start_taken';
  static const reminderOpened = 'reminder_opened';
  static const notificationsListOpened = 'notifications_list_opened';
  static const paywallShown = 'paywall_shown';
  static const purchaseStarted = 'purchase_started';
  static const purchaseCompleted = 'purchase_completed';
  static const purchaseCancelled = 'purchase_cancelled';
  static const purchaseFailed = 'purchase_failed';
  static const restoreCompleted = 'restore_completed';
  static const widgetLockedTap = 'widget_locked_tap';
  static const pomodoroWidgetStarted = 'pomodoro_widget_started';
  static const pomodoroWidgetFinished = 'pomodoro_widget_finished';
}

/// Where the Plus screen was opened from (`paywall_shown`).
enum PaywallSource {
  /// Settings › Perseveo Plus.
  settings,

  /// Creating or unarchiving a second active project on the free plan.
  projectLimit,

  /// The one-time offer after three weeks of kept blocks.
  weekThree,

  /// `perseveo://plus` (e.g. a locked home-screen widget) or any other
  /// link to `/plus`.
  link,
}

/// Which Plus package (`purchase_*`): `monthly` or `annual`.
enum PlusPackageKind { monthly, annual }

/// Which notification was opened (`reminder_opened`).
enum ReminderOpenedKind {
  /// The Projects reminder 15 minutes before a session.
  lead,

  /// The Projects reminder at a session's start.
  start,

  /// A goal deadline reminder.
  deadline,

  /// A plan task delivery reminder.
  planTask,

  /// A Projects reminder scheduled by an older version (`project:<id>`):
  /// lead, deadline or plan task, not known.
  projectUnknown,

  /// A habit reminder.
  habit,

  /// The reminder check's test notification.
  test,

  /// The focus timer's "Block done".
  blockDone,

  /// A focus timer phase change (break / back to work).
  phase,
}

/// How a notification was opened.
enum ReminderOpenedAction {
  /// A plain tap on the notification.
  tap,

  /// Its "Start focus" action.
  startFocus,
}

/// Why the "make the plan lighter" sheet opened (bad-day kit).
enum ShrinkSource {
  /// Two sessions in a row of a project did not happen.
  afterSkips,

  /// "Make it lighter" on the two-week check-in.
  checkIn,
}

/// How the plan was made lighter.
enum ShrinkKind { shorter, fewer }

/// The answer on the two-week check-in.
enum CheckInChoice { lighter, keepGoing }

/// The natural boundary a fresh start was taken at.
enum FreshStartBoundaryName { monday, fourWeeksLeft }

/// Where the reminder test ran.
enum ReminderTestSource {
  /// The last step of the onboarding wizard.
  setup,

  /// Settings › "Check that reminders arrive".
  settings,
}

/// The user's answer to the reminder test.
enum ReminderTestResult {
  /// "I got it".
  passed,

  /// "It didn't arrive".
  failed,

  /// "Skip this check" (or "Not now" for reminders in setup).
  skipped,
}

/// Where the goal's progress view (countdown, sessions done, hours bank on
/// the goal screen) was opened from.
enum ProgressViewSource {
  /// A goal's progress card on the Today tab.
  today,

  /// The goal screen opened any other way (Goals tab, project screen).
  goal,

  /// The countdown line of the Focus widget.
  widgetTap,
}

/// How the user signed in or up.
enum SignInMethod { email, google, apple }

/// Where a project or goal was created.
enum CreationSource {
  /// The onboarding wizard (project + goal + blocks in one go).
  onboarding,

  /// The Projects tab / project details (one at a time).
  manual,
}

/// The choice on the "plans change" (missed block) sheet.
enum MissedBlockAction { move, shrink, letGo }

/// Typed helpers, so every call site sends the same small property set.
extension AnalyticsEventsX on Analytics {
  void signUp(SignInMethod method) =>
      capture(AnalyticsEvents.signUp, {'method': method.name});

  void signIn(SignInMethod method) =>
      capture(AnalyticsEvents.signIn, {'method': method.name});

  void signOut() => capture(AnalyticsEvents.signOut);

  void onboardingCompleted({required int timeBlocks}) => capture(
    AnalyticsEvents.onboardingCompleted,
    {'time_blocks': timeBlocks},
  );

  void projectCreated(CreationSource source) =>
      capture(AnalyticsEvents.projectCreated, {'source': source.name});

  void goalCreated(
    CreationSource source, {
    int planTasks = 0,
    int habits = 0,
  }) => capture(AnalyticsEvents.goalCreated, {
    'source': source.name,
    'plan_tasks': planTasks,
    'habits': habits,
  });

  /// [recurrence]: `weekly` or `monthly`; [days]: how many weekdays or
  /// month days it repeats on; [minutes]: its length.
  void timeBlockCreated({
    required String recurrence,
    required int days,
    required int minutes,
  }) => capture(AnalyticsEvents.timeBlockCreated, {
    'recurrence': recurrence,
    'days': days,
    'minutes': minutes,
  });

  void habitCreated({required bool forGoal}) =>
      capture(AnalyticsEvents.habitCreated, {'for_goal': forGoal});

  void focusStarted({required int plannedMinutes}) => capture(
    AnalyticsEvents.focusStarted,
    {'planned_minutes': plannedMinutes},
  );

  void focusFinished({required bool attended, required int minutes}) =>
      capture(AnalyticsEvents.focusFinished, {
        'attended': attended ? 'yes' : 'no',
        'minutes': minutes,
      });

  void focusAbandoned({required int minutes}) =>
      capture(AnalyticsEvents.focusAbandoned, {'minutes': minutes});

  void missedBlockChoice(MissedBlockAction action) => capture(
    AnalyticsEvents.missedBlockChoice,
    {'choice': _snake(action.name)},
  );

  void planExported() => capture(AnalyticsEvents.planExported);

  void accountDeleted() => capture(AnalyticsEvents.accountDeleted);

  /// [platform]: `android`, `ios`, `web` or `other`.
  void reminderTest(
    ReminderTestResult result, {
    required ReminderTestSource source,
    required String platform,
  }) => capture(
    switch (result) {
      ReminderTestResult.passed => AnalyticsEvents.reminderTestPassed,
      ReminderTestResult.failed => AnalyticsEvents.reminderTestFailed,
      ReminderTestResult.skipped => AnalyticsEvents.reminderTestSkipped,
    },
    {'platform': platform, 'source': source.name},
  );

  /// The week-2 re-check raised its Today warning. [issue]: the main
  /// reason (a fixed `ReminderIssue` name, snake_case); [shows]: 1 the
  /// first time, 2 when shown again after a dismissal.
  void reminderRecheckWarningShown({
    required String platform,
    required String issue,
    required int shows,
  }) => capture(AnalyticsEvents.reminderRecheckWarningShown, {
    'platform': platform,
    'issue': _snake(issue),
    'shows': shows,
  });

  /// [where]: `today`, `goal` or `widget_tap`.
  void progressViewOpened(ProgressViewSource where) => capture(
    AnalyticsEvents.progressViewOpened,
    {'where': _snake(where.name)},
  );

  /// [source]: `after_skips` or `check_in`.
  void shrinkOffered(ShrinkSource source) =>
      capture(AnalyticsEvents.shrinkOffered, {'source': _snake(source.name)});

  /// [kind]: `shorter` or `fewer`.
  void shrinkAccepted(ShrinkKind kind) =>
      capture(AnalyticsEvents.shrinkAccepted, {'kind': kind.name});

  /// [choice]: `lighter` or `keep_going`.
  void checkinAnswered(CheckInChoice choice) =>
      capture(AnalyticsEvents.checkinAnswered, {'choice': _snake(choice.name)});

  /// [boundary]: `monday` or `four_weeks_left`.
  void freshStartTaken(FreshStartBoundaryName boundary) => capture(
    AnalyticsEvents.freshStartTaken,
    {'boundary': _snake(boundary.name)},
  );

  /// A notification was opened (tap or action, also the one that launched
  /// the app). [platform]: `ios` / `android`; [minutesFromBlockStart]: for
  /// lead and start reminders only, when known (negative before the start).
  void reminderOpened(
    ReminderOpenedKind kind, {
    required ReminderOpenedAction action,
    required String platform,
    int? minutesFromBlockStart,
  }) => capture(AnalyticsEvents.reminderOpened, {
    'platform': platform,
    'kind': _snake(kind.name),
    'action': _snake(action.name),
    if (minutesFromBlockStart != null &&
        (kind == ReminderOpenedKind.lead || kind == ReminderOpenedKind.start))
      'minutes_from_block_start': minutesFromBlockStart,
  });

  /// The notifications list was opened (from the Today bell). [unread]:
  /// how many entries were unread, capped at 20; [total]: how many are
  /// listed, capped at 100. Counts only.
  void notificationsListOpened({required int unread, required int total}) =>
      capture(AnalyticsEvents.notificationsListOpened, {
        'unread': unread.clamp(0, 20),
        'total': total.clamp(0, 100),
      });

  /// The Plus screen opened. [source]: `settings`, `project_limit`,
  /// `week_three` or `link`.
  void paywallShown(PaywallSource source) =>
      capture(AnalyticsEvents.paywallShown, {'source': _snake(source.name)});

  /// The store sheet was opened for [package]. No prices are sent.
  void purchaseStarted(PlusPackageKind package) =>
      capture(AnalyticsEvents.purchaseStarted, {'package': package.name});

  /// Bought; [trial]: the purchase started the free trial.
  void purchaseCompleted(PlusPackageKind package, {required bool trial}) =>
      capture(AnalyticsEvents.purchaseCompleted, {
        'package': package.name,
        'trial': trial ? 'yes' : 'no',
      });

  void purchaseCancelled(PlusPackageKind package) =>
      capture(AnalyticsEvents.purchaseCancelled, {'package': package.name});

  /// [code]: a fixed snake_case error code of the store / RevenueCat
  /// (`network_error`, `store_problem_error`...), never a message.
  void purchaseFailed(PlusPackageKind package, {required String code}) =>
      capture(AnalyticsEvents.purchaseFailed, {
        'package': package.name,
        'code': _snake(code),
      });

  /// Restore finished; [plus]: Plus is active afterwards.
  void restoreCompleted({required bool plus}) =>
      capture(AnalyticsEvents.restoreCompleted, {'plus': plus ? 'yes' : 'no'});

  /// A locked home-screen widget was tapped (it opened `/plus`). [widget]:
  /// `today_habits`, `work_split`, `focus` or `pomodoro` (any other value
  /// is dropped).
  void widgetLockedTap(String widget) {
    if (!_widgetKinds.contains(widget)) return;
    capture(AnalyticsEvents.widgetLockedTap, {'widget': widget});
  }

  /// The Pomodoro widget's Start was pressed ([minutes]: its length). Sent
  /// by the app on its next start or resume (the widget records it).
  void pomodoroWidgetStarted({required int minutes}) => capture(
    AnalyticsEvents.pomodoroWidgetStarted,
    {'minutes': minutes},
  );

  /// A Pomodoro started on the widget ran to its end (sent on the next app
  /// start or resume, or when the in-app view sees it done).
  void pomodoroWidgetFinished() =>
      capture(AnalyticsEvents.pomodoroWidgetFinished);
}

/// The widget kinds `widget_locked_tap` accepts (the same values as
/// `WidgetConstants.widgetKinds`).
const _widgetKinds = {'today_habits', 'work_split', 'focus', 'pomodoro'};

/// `letGo` → `let_go`.
String _snake(String camel) => camel.replaceAllMapped(
  RegExp('[A-Z]'),
  (m) => '_${m[0]!.toLowerCase()}',
);

/// [d] in whole minutes, rounded to the nearest minute.
int roundedMinutes(Duration d) => (d.inSeconds / 60).round();
