/// Product analytics (docs/ANALYTICS.md). The app only talks to [Analytics]:
/// `SdkAnalytics` + `PostHogBackend` in builds with a POSTHOG_API_KEY,
/// [NoopAnalytics] otherwise (tests, local runs), `FakeAnalytics` in tests.
///
/// Rules for every event: snake_case names, a few fixed properties, never
/// free text, titles or labels the user typed, never an email or a name.
/// The user is identified by the Supabase user id only.
library;

/// The analytics service. Calls never throw and never wait for the network.
abstract class Analytics {
  /// Whether events are sent right now (consent given / not required, and
  /// not opted out). While false every call except [identify]'s bookkeeping
  /// and [reset] is dropped.
  bool get enabled;

  /// Turns sending on (consent given, or not required here) or off (opted
  /// out, or consent not given yet). Driven by the consent controller only.
  Future<void> setEnabled(bool enabled);

  /// Sends [event] with [properties] (fixed values only; see the library
  /// doc).
  void capture(String event, [Map<String, Object> properties = const {}]);

  /// A screen view: [name] is a route template name (`project`, never a
  /// path with ids).
  void screen(String name);

  /// Links the next events to the Supabase user [userId]. Remembered while
  /// disabled and sent once sending is enabled.
  void identify(String userId);

  /// Forgets the user (sign-out, account deletion): the next events are
  /// anonymous again.
  void reset();

  /// An error or crash (`$exception`). [fatal] for uncaught errors.
  void captureException(
    Object error,
    StackTrace? stackTrace, {
    bool fatal = false,
  });

  /// Sends queued events now (before an account is deleted).
  Future<void> flush();
}

/// Sends nothing (no POSTHOG_API_KEY: tests, local runs).
class NoopAnalytics implements Analytics {
  const NoopAnalytics();

  @override
  bool get enabled => false;

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  void capture(String event, [Map<String, Object> properties = const {}]) {}

  @override
  void screen(String name) {}

  @override
  void identify(String userId) {}

  @override
  void reset() {}

  @override
  void captureException(
    Object error,
    StackTrace? stackTrace, {
    bool fatal = false,
  }) {}

  @override
  Future<void> flush() async {}
}
