import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import '../config/env.dart';
import 'analytics.dart';
import 'posthog_web_loader_stub.dart'
    if (dart.library.js_interop) 'posthog_web_loader_web.dart';
import 'sdk_analytics.dart';

/// The analytics service for this build: PostHog when [apiKey] is set,
/// otherwise the no-op (tests, local runs without the define).
Analytics createAnalytics({String apiKey = posthogApiKey}) {
  if (apiKey.trim().isEmpty) return const NoopAnalytics();
  return SdkAnalytics(
    PostHogBackend(apiKey.trim()),
    superProperties: analyticsSuperProperties(),
  );
}

/// `app_version` (the build name, e.g. 1.0.3) and `platform` (ios, android,
/// web), sent with every event.
Map<String, Object> analyticsSuperProperties() {
  const version = String.fromEnvironment('FLUTTER_BUILD_NAME');
  return {
    if (version.isNotEmpty) 'app_version': version,
    'platform': analyticsPlatform(),
  };
}

/// ios, android, web, or the other platform's name.
String analyticsPlatform() =>
    kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

/// PostHog EU cloud, configured in code (the native auto-init is disabled in
/// AndroidManifest.xml and Info.plist) so it only starts after consent:
/// no session replay, no tap autocapture, no feature flags or surveys,
/// person profiles for identified users only.
class PostHogBackend implements AnalyticsBackend {
  final String apiKey;

  PostHogBackend(this.apiKey);

  Posthog get _posthog => Posthog();

  @override
  Future<void> setup() async {
    // Web: posthog_flutter drives a posthog-js instance the page must load
    // first; it is only loaded now, after consent.
    await loadPostHogJs(apiKey: apiKey, host: posthogHost);
    final config = PostHogConfig(apiKey, beforeSend: [stripPageLocation])
      ..host = posthogHost
      ..personProfiles = PostHogPersonProfiles.identifiedOnly
      ..sessionReplay = false
      ..preloadFeatureFlags = false
      ..sendFeatureFlagEvent = false
      ..surveys = false
      ..capturePushNotificationSubscriptions = false
      ..capturePushNotificationOpened = false
      ..optOut = false;
    config.rageClickConfig.enabled = false;
    // Native crashes (Android exceptions, iOS signals) as $exception; the
    // Dart errors come through the app's own chained handlers
    // (installAnalyticsErrorHandlers), so the SDK's Dart autocapture stays
    // off and nothing is reported twice.
    config.errorTrackingConfig
      ..captureNativeExceptions = true
      ..inAppIncludes.add('habit_quest');
    await _posthog.setup(config);
  }

  @override
  Future<void> optIn() => _posthog.optIn();

  @override
  Future<void> optOut() => _posthog.optOut();

  @override
  Future<void> register(String key, Object value) =>
      _posthog.register(key, value);

  @override
  Future<void> capture(String event, Map<String, Object> properties) =>
      _posthog.capture(
        eventName: event,
        properties: properties.isEmpty ? null : properties,
      );

  @override
  Future<void> screen(String name) => _posthog.screen(screenName: name);

  @override
  Future<void> identify(String userId) => _posthog.identify(userId: userId);

  @override
  Future<void> reset() => _posthog.reset();

  @override
  Future<void> captureException(
    Object error,
    StackTrace? stackTrace,
    Map<String, Object> properties,
  ) => _posthog.captureException(
    error: error,
    stackTrace: stackTrace,
    properties: properties,
  );

  @override
  Future<void> flush() => _posthog.flush();
}

/// Web pages carry ids in their URL (`/projects/<id>`): drop the page
/// location PostHog would add; the screen name says where the user is.
PostHogEvent? stripPageLocation(PostHogEvent event) {
  event.properties
    ?..remove(r'$current_url')
    ..remove(r'$pathname')
    ..remove(r'$referrer');
  return event;
}
