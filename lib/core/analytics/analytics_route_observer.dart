import 'package:go_router/go_router.dart';

import 'analytics.dart';

/// Screen names per route template. Only these are ever sent: a route that
/// is not listed (redirect-only routes, the splash) sends nothing, and an
/// id in a path never leaves the device.
const Map<String, String> analyticsScreenNames = {
  '/today': 'today',
  '/habits': 'habits',
  '/habits/new': 'habit_new',
  '/habits/:id': 'habit',
  '/habits/:id/edit': 'habit_edit',
  '/week': 'week',
  '/projects': 'projects',
  '/projects/:id': 'project',
  '/projects/:id/goals/new': 'goal_new',
  '/projects/:id/goals/:gid': 'goal',
  '/focus': 'focus',
  '/focus/start': 'focus',
  '/focus/end': 'focus',
  '/profile': 'profile',
  '/profile/settings': 'settings',
  '/profile/settings/reminders': 'reminder_check',
  '/welcome': 'welcome',
  '/plus': 'plus',
  '/pomodoro': 'pomodoro',
  '/login': 'login',
  '/quotes': 'quotes',
  '/quotes/saved': 'saved_quotes',
};

/// The route template of the page on top of [config] (`/projects/:id`),
/// including pages pushed on top (`context.push`); `null` when empty.
String? topRouteTemplate(RouteMatchList config) {
  if (config.isEmpty || config.isError) return null;
  final last = config.last;
  if (last is ImperativeRouteMatch) return last.matches.fullPath;
  return config.fullPath;
}

/// The screen name for [config], or `null` when it is not a tracked screen.
String? analyticsScreenName(RouteMatchList config) {
  final template = topRouteTemplate(config);
  return template == null ? null : analyticsScreenNames[template];
}

/// Sends a screen view each time the router shows another screen.
///
/// It observes the [GoRouter] itself (its delegate's current configuration)
/// rather than a `NavigatorObserver`: the tabs live in a
/// `StatefulShellRoute` with one navigator per branch, which a root
/// navigator observer never sees, while the router's configuration always
/// knows the top route, including tab switches and pushed pages. The same
/// screen twice in a row (a query change, a rebuild) is sent once.
class AnalyticsRouteObserver {
  final GoRouter router;
  final Analytics analytics;
  String? _last;

  AnalyticsRouteObserver({required this.router, required this.analytics}) {
    router.routerDelegate.addListener(_onChange);
    _onChange();
  }

  void _onChange() {
    final name = analyticsScreenName(router.routerDelegate.currentConfiguration);
    if (name == null || name == _last) return;
    _last = name;
    analytics.screen(name);
  }

  void dispose() => router.routerDelegate.removeListener(_onChange);
}
