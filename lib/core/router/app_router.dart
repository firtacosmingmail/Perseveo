import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_callback.dart';
import '../../features/auth/auth_providers.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/focus/ui/focus_screen.dart';
import '../../features/habit_details/habit_details_screen.dart';
import '../../features/habits/habit_form_screen.dart';
import '../../features/habits/habits_screen.dart';
import '../../features/notifications/in_app_reminder.dart';
import '../../features/notifications/reminder_check/ui/reminder_check_screen.dart';
import '../../features/onboarding/ui/onboarding_gate.dart';
import '../../features/onboarding/ui/welcome_screen.dart';
import '../../features/notifications/inbox/ui/notifications_screen.dart';
import '../../features/plus/ui/paywall_screen.dart';
import '../../features/pomodoro/pomodoro_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/projects/ui/project_details_screen.dart';
import '../../features/projects/ui/projects_screen.dart';
import '../../features/projects/ui/goal_editor_screen.dart';
import '../../features/projects/ui/new_goal_wizard_screen.dart';
import '../../features/quotes/quotes_screen.dart';
import '../../features/quotes/saved_quotes_screen.dart';
import '../../features/settings/privacy_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/today/today_screen.dart';
import '../../features/widgets_bridge/widget_bridge.dart';
import '../../features/widgets_bridge/widget_links.dart';
import '../analytics/analytics_providers.dart';
import '../analytics/analytics_route_observer.dart';
import '../widgets/message_view.dart';
import 'app_routes.dart';
import 'app_shell.dart';
import 'auth_redirect.dart';

/// Builds the app's router. Detail and form routes are pushed on the root
/// navigator (full screen, above the bottom navigation).
///
/// With [authState], every navigation goes through the auth gate
/// ([authRedirect]); [refreshListenable] should notify when it changes.
/// Without it there is no gate (routing-only tests).
///
/// The email confirmation deep link `perseveo://auth-callback?...` is
/// mapped to `/auth-callback?...`. Signed out it lands on the login screen
/// with the outcome; signed in, [onAuthCallback] is called (default: a
/// snackbar on [appScaffoldMessengerKey]) and the user stays where they were.
///
/// Home-screen widget links (`perseveo://open`, `perseveo://quotes` of the
/// retired Daily quote widget, `perseveo://widget/toggle?habitId=`) map to
/// the Today tab; for a check-off link [onWidgetToggle] is called with the
/// habit id. See [widgetDeepLinkLocation] for the others.
///
/// The bottom bar has three tabs: Today ([AppRoutes.today], with All habits
/// [AppRoutes.habits] stacked on it), Week ([AppRoutes.week]) and Goals
/// ([AppRoutes.projects]).
GoRouter createRouter({
  String initialLocation = AppRoutes.today,
  AuthState Function()? authState,
  Listenable? refreshListenable,
  void Function(AuthCallbackResult result)? onAuthCallback,
  void Function(String habitId)? onWidgetToggle,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  late final GoRouter router;

  // Signed in: report the outcome and stay on the current page.
  String authCallbackWhileSignedIn(Uri uri) {
    final result = AuthCallbackResult.fromQuery(uri.queryParameters);
    if (result != null) (onAuthCallback ?? showAuthCallbackSnackBar)(result);
    final current = router.routerDelegate.currentConfiguration;
    if (current.isEmpty) return AppRoutes.today;
    final location = current.uri;
    final path = location.path;
    if (path == AppRoutes.authCallback ||
        path == AppRoutes.login ||
        path == AppRoutes.splash) {
      return AppRoutes.today;
    }
    return location.toString();
  }

  router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final deepLink = deepLinkLocation(state.uri);
      if (deepLink != null) return deepLink;
      final widgetLink = widgetDeepLinkLocation(state.uri);
      if (widgetLink != null) {
        final habitId = toggleHabitId(state.uri);
        if (habitId != null) onWidgetToggle?.call(habitId);
        return widgetLink;
      }
      if (authState == null) return null;
      return authRedirect(authState(), state.uri);
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(),
      body: MessageView(
        key: const ValueKey('route-not-found'),
        emoji: '🧭',
        title: 'Page not found',
        message: 'There is nothing at “${state.uri.path}”.',
        action: FilledButton.icon(
          onPressed: () => context.go(AppRoutes.today),
          icon: const Icon(Icons.arrow_back_rounded),
          label: const Text('Back to Today'),
        ),
      ),
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => AppRoutes.today),
      // Old tab locations (links saved before Today / Week / Goals).
      GoRoute(
        path: AppRoutes.legacyCalendar,
        redirect: (_, state) => Uri(
          path: AppRoutes.week,
          queryParameters: state.uri.queryParameters.isEmpty
              ? null
              : state.uri.queryParameters,
        ).toString(),
      ),
      GoRoute(path: AppRoutes.legacyQuest, redirect: (_, _) => AppRoutes.today),
      GoRoute(
        path: AppRoutes.legacyPublicQuote,
        redirect: (_, _) => AppRoutes.today,
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, state) => LoginScreen(
          // Keyed so a new confirmation outcome rebuilds the screen state.
          key: ValueKey('login-${state.uri.query}'),
          callback: AuthCallbackResult.fromQuery(state.uri.queryParameters),
        ),
      ),
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      // Full screen above the bottom navigation (from the Today header).
      GoRoute(
        path: AppRoutes.profile,
        builder: (_, _) => const ProfileScreen(),
        routes: [
          GoRoute(
            path: 'settings',
            builder: (_, _) => const SettingsScreen(),
            routes: [
              GoRoute(
                path: 'reminders',
                builder: (_, _) => const ReminderCheckScreen(),
              ),
              GoRoute(
                path: 'privacy',
                builder: (_, _) => const PrivacyScreen(),
              ),
            ],
          ),
        ],
      ),
      // Full screen above the bottom navigation (the Today header's bell).
      GoRoute(
        path: AppRoutes.notifications,
        builder: (_, _) => const NotificationsScreen(),
      ),
      // Full screen, from Profile's Saved quotes only (quotes are no longer
      // on the first-run path).
      GoRoute(
        path: AppRoutes.quotes,
        builder: (_, _) => const QuotesScreen(),
        routes: [
          GoRoute(path: 'saved', builder: (_, _) => const SavedQuotesScreen()),
        ],
      ),
      // Never rendered: signed out the auth gate sends it to /login with the
      // outcome; signed in (or without a gate) this redirect handles it.
      GoRoute(
        path: AppRoutes.authCallback,
        redirect: (_, state) => authState?.call() is SignedIn
            ? authCallbackWhileSignedIn(state.uri)
            : loginWithCallback(state.uri),
      ),
      // The onboarding wizard, full screen (docs/PROJECTS.md "Onboarding").
      // Behind FeatureFlags.onboarding: the screen shows a placeholder when
      // off.
      GoRoute(
        path: AppRoutes.welcome,
        builder: (_, state) => WelcomeScreen(
          fromNewProject: state.uri.queryParameters['from'] == 'new',
        ),
      ),
      // Perseveo Plus, full screen (docs/PLUS.md); deep link perseveo://plus.
      GoRoute(
        path: AppRoutes.plus,
        builder: (_, state) => PaywallScreen(
          source: paywallSourceFor(
            state.uri.queryParameters[AppRoutes.plusFromParam],
          ),
          lockedWidget: state.uri.queryParameters[AppRoutes.plusWidgetParam],
        ),
      ),
      // The Pomodoro widget's timer, full screen (docs/WIDGETS.md "Pomodoro
      // widget"); deep link perseveo://pomodoro. Reads the shared state.
      GoRoute(
        path: AppRoutes.pomodoro,
        builder: (_, _) => const PomodoroScreen(),
      ),
      // The focus timer, full screen above the tabs (docs/FOCUS.md). Behind
      // FeatureFlags.focusTimer: the screen shows a placeholder when off.
      GoRoute(
        path: AppRoutes.focus,
        builder: (_, _) => const FocusScreen(),
        routes: [
          GoRoute(
            path: 'start',
            builder: (_, state) {
              final q = state.uri.queryParameters;
              final block = q[AppRoutes.focusBlockParam];
              // Without a block (the iOS "Start focus" App Intent): the
              // current or next block of today.
              if (block == null || block.isEmpty) {
                return FocusScreen(
                  key: ValueKey('focus-start-next-${state.uri.query}'),
                  startNext: true,
                );
              }
              return FocusScreen(
                key: ValueKey('focus-start-${state.uri.query}'),
                startBlockId: block,
                startDate: parseWidgetDate(q[AppRoutes.focusDateParam]),
              );
            },
          ),
          // The iOS "End focus" App Intent: finishes the running session.
          GoRoute(
            path: 'end',
            builder: (_, state) => FocusScreen(
              key: ValueKey('focus-end-${state.uri.query}'),
              finishOnOpen: true,
            ),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            OnboardingGate(child: AppShell(navigationShell: shell)),
        branches: [
          // Today, with All habits stacked on it in the same tab.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.today,
                builder: (_, _) => const TodayScreen(),
              ),
              GoRoute(
                path: AppRoutes.habits,
                builder: (_, _) => const HabitsScreen(),
                routes: [
                  // 'new' must come before ':id'.
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, state) => HabitFormScreen(
                      goalId: state.uri.queryParameters['goal'],
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, state) => HabitDetailsScreen(
                      habitId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (_, state) => HabitFormScreen(
                          habitId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // Week: the Work split week; the month grid behind a toggle.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.week,
                builder: (_, state) {
                  final q = state.uri.queryParameters;
                  final month =
                      q[AppRoutes.weekViewParam] == AppRoutes.weekViewMonth;
                  final date = parseWidgetDate(q[AppRoutes.weekDateParam]);
                  return CalendarScreen(
                    // A new deep link (another view or day) rebuilds the
                    // screen; the plain tab keeps its state.
                    key: ValueKey('week-${state.uri.query}'),
                    initialMode:
                        month ? CalendarMode.month : CalendarMode.workSplit,
                    initialDate: date,
                  );
                },
              ),
            ],
          ),
          // Goals: projects, their goals, plans and time blocks.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.projects,
                builder: (_, _) => const ProjectsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, state) => ProjectDetailsScreen(
                      projectId: state.pathParameters['id']!,
                    ),
                    routes: [
                      // 'goals/new' must come before 'goals/:gid'.
                      GoRoute(
                        path: 'goals/new',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (_, state) => NewGoalWizardScreen(
                          projectId: state.pathParameters['id']!,
                        ),
                      ),
                      GoRoute(
                        path: 'goals/:gid',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (_, state) => GoalEditorScreen(
                          projectId: state.pathParameters['id']!,
                          goalId: state.pathParameters['gid']!,
                          openedFrom: state
                              .uri
                              .queryParameters[AppRoutes.goalFromParam],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  return router;
}

/// Shows the email confirmation outcome as an app-wide snackbar (after the
/// current frame, since this runs during routing).
void showAuthCallbackSnackBar(AuthCallbackResult result) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    appScaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        key: const ValueKey('auth-callback-snackbar'),
        content: Text(result.snackText),
      ),
    );
  });
  WidgetsBinding.instance.ensureVisualUpdate();
}

/// Builds the app router with the auth gate wired to
/// [authControllerProvider] (go_router's `refreshListenable` follows it).
GoRouter createAppRouter(Ref ref, {String initialLocation = AppRoutes.today}) {
  final auth = ValueNotifier<AuthState>(ref.read(authControllerProvider));
  ref.listen(authControllerProvider, (_, next) => auth.value = next);
  final router = createRouter(
    initialLocation: initialLocation,
    authState: () => auth.value,
    refreshListenable: auth,
    onWidgetToggle: (habitId) =>
        ref.read(widgetLinkHandlerProvider).toggle(habitId),
  );
  // Screen views (docs/ANALYTICS.md), by route template name.
  final screens = AnalyticsRouteObserver(
    router: router,
    analytics: ref.read(analyticsProvider),
  );
  ref.onDispose(() {
    screens.dispose();
    router.dispose();
    auth.dispose();
  });
  return router;
}

/// The app's [GoRouter]; override in tests to start elsewhere (see
/// [createAppRouter]).
final routerProvider = Provider<GoRouter>((ref) => createAppRouter(ref));
