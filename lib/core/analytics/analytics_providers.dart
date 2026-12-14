import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import 'analytics.dart';

/// The app's analytics service. `main.dart` overrides it with
/// `createAnalytics()` (PostHog when POSTHOG_API_KEY is set); tests get the
/// no-op unless they override it with a `FakeAnalytics`.
final analyticsProvider = Provider<Analytics>((ref) => const NoopAnalytics());

/// Whether this build can send analytics at all (a POSTHOG_API_KEY was
/// given). Without it the consent prompt and the Settings switch are hidden.
final analyticsAvailableProvider = Provider<bool>(
  (ref) => posthogApiKey.trim().isNotEmpty,
);
