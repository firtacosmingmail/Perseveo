/// Route paths. Prefer these helpers over string literals.
abstract final class AppRoutes {
  /// Today tab (the app's home): the next block with "Start focus",
  /// today's tasks due and today's habits.
  static const today = '/today';

  /// Week tab: the Work split week, with the month grid behind a toggle.
  static const week = '/week';

  /// Projects tab (labelled "Goals" before): the list of projects (active + archived) and their goals.
  static const projects = '/projects';

  /// Every habit (today's, the others and the archived ones), stacked on
  /// the Today tab ("All habits").
  static const habits = '/habits';
  static const newHabit = '/habits/new';
  static const login = '/login';
  static const profile = '/profile';

  /// The notifications list (the bell in the Today header).
  static const notifications = '/notifications';

  /// Settings (notification toggles), reached from Profile.
  static const settings = '/profile/settings';

  /// The reminder test and fix guide (Settings, Today's reminder warning).
  static const reminderCheck = '/profile/settings/reminders';

  /// Settings › Privacy: calendar, ads and analytics in plain words.
  static const privacy = '/profile/settings/privacy';
  static const splash = '/splash';

  /// Today's quote and the past days' quotes (reached from Saved quotes).
  static const quotes = '/quotes';

  /// The user's loved quotes (Profile).
  static const savedQuotes = '/quotes/saved';

  /// Email confirmation deep link (`perseveo://auth-callback?...`).
  static const authCallback = '/auth-callback';

  /// Old tab locations, kept as redirects for links saved before the
  /// Today / Week / Goals bar: `/calendar` → [week] (query kept), `/quest`
  /// → [today], `/quote` (the retired signed-out quote screen) → [today].
  static const legacyCalendar = '/calendar';
  static const legacyQuest = '/quest';
  static const legacyPublicQuote = '/quote';

  /// Query parameter of [week]: `month` opens the month grid (default: the
  /// Work split week). `workSplit` is accepted too (old links).
  static const weekViewParam = 'view';
  static const weekViewMonth = 'month';
  static const weekViewWorkSplit = 'workSplit';

  /// Query parameter of [week]: the day (`yyyy-MM-dd`) to open on.
  static const weekDateParam = 'date';

  /// The Week tab on the week of [date] (`yyyy-MM-dd`; today when `null`).
  static String weekOf([String? date]) =>
      date == null ? week : '$week?$weekDateParam=$date';

  /// The onboarding wizard (docs/PROJECTS.md "Onboarding"). Opened on
  /// its own after sign-in for an account without projects, and from
  /// "New project" ([welcomeFromNewProject]).
  static const welcome = '/welcome';

  /// [welcome] opened from "New project" (closing returns there).
  static const welcomeFromNewProject = '/welcome?from=new';

  /// The focus timer (docs/FOCUS.md): the running or paused session.
  static const focus = '/focus';

  /// Starts a focus session on a block session, then shows [focus].
  static const focusStartPath = '/focus/start';

  /// Finishes the running focus session, then shows [focus] (the iOS
  /// "End focus" App Intent, `perseveo://focus/end`).
  static const focusEndPath = '/focus/end';

  /// Query parameters of [focusStartPath]: the time block id and the day
  /// (`yyyy-MM-dd`, today when missing).
  static const focusBlockParam = 'block';
  static const focusDateParam = 'date';

  /// `/focus/start?block=<timeBlockId>&date=<yyyy-MM-dd>`.
  static String focusStart(String timeBlockId, [String? date]) =>
      Uri(path: focusStartPath, queryParameters: {
        focusBlockParam: timeBlockId,
        focusDateParam: ?date,
      }).toString();

  /// The Perseveo Plus screen (docs/PLUS.md), full screen. Deep link
  /// `perseveo://plus`. [plusFromParam] says where it was opened from
  /// (analytics only).
  static const plus = '/plus';
  static const plusFromParam = 'from';
  static const plusFromSettings = 'settings';
  static const plusFromProjectLimit = 'project_limit';
  static const plusFromWeekThree = 'week_three';
  static const plusFromLink = 'link';

  /// `/plus?from=<source>`.
  static String plusFrom(String source) => '$plus?$plusFromParam=$source';

  /// Query parameter of [plus]: the kind of locked home-screen widget that
  /// was tapped (`perseveo://plus?widget=pomodoro`), for `widget_locked_tap`.
  static const plusWidgetParam = 'widget';

  /// `/plus?from=link&widget=<kind>` (a locked widget's tap).
  static String plusFromWidget(String kind) =>
      '${plusFrom(plusFromLink)}&$plusWidgetParam=${Uri.encodeQueryComponent(kind)}';

  /// The Pomodoro widget's in-app view (docs/WIDGETS.md "Pomodoro widget"),
  /// full screen. Deep link `perseveo://pomodoro`.
  static const pomodoro = '/pomodoro';

  static String habitDetails(String id) => '/habits/$id';
  static String editHabit(String id) => '/habits/$id/edit';

  /// New habit with [goalId] pre-filled (Phase 4, "habits for this goal").
  static String newHabitForGoal(String goalId) =>
      '$newHabit?goal=${Uri.encodeQueryComponent(goalId)}';

  /// Project details: goals, time blocks, work split, sessions.
  static String projectDetails(String id) => '/projects/$id';

  /// New-goal wizard in project [projectId] (goal, deadline, plan, actions).
  static String newGoal(String projectId) => '/projects/$projectId/goals/new';

  /// Goal editor: title, deadline, status, plan and consistent actions.
  /// [from] (`today` / `widget`) only tells the progress analytics where it
  /// was opened from ([goalFromParam]).
  static String goalEditor(String projectId, String goalId, {String? from}) =>
      '/projects/$projectId/goals/$goalId'
      '${from == null ? '' : '?$goalFromParam=$from'}';

  /// Query parameter of [goalEditor]: where the goal screen was opened from.
  static const goalFromParam = 'from';
  static const goalFromToday = 'today';
  static const goalFromWidget = 'widget';
}
