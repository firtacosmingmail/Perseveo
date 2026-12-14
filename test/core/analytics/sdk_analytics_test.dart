import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics.dart';
import 'package:habit_quest/core/analytics/analytics_error_handlers.dart';
import 'package:habit_quest/core/analytics/analytics_events.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/analytics/posthog_backend.dart';
import 'package:habit_quest/core/analytics/sdk_analytics.dart';
import 'package:habit_quest/core/config/env.dart';

/// Records every SDK call as a string.
class RecordingBackend implements AnalyticsBackend {
  final calls = <String>[];

  @override
  Future<void> setup() async => calls.add('setup');
  @override
  Future<void> optIn() async => calls.add('optIn');
  @override
  Future<void> optOut() async => calls.add('optOut');
  @override
  Future<void> register(String key, Object value) async =>
      calls.add('register $key=$value');
  @override
  Future<void> capture(String event, Map<String, Object> properties) async =>
      calls.add(properties.isEmpty ? 'capture $event' : 'capture $event $properties');
  @override
  Future<void> screen(String name) async => calls.add('screen $name');
  @override
  Future<void> identify(String userId) async => calls.add('identify $userId');
  @override
  Future<void> reset() async => calls.add('reset');
  @override
  Future<void> captureException(
    Object error,
    StackTrace? stackTrace,
    Map<String, Object> properties,
  ) async => calls.add('exception $error $properties');
  @override
  Future<void> flush() async => calls.add('flush');
}

void main() {
  late RecordingBackend backend;
  late SdkAnalytics analytics;

  setUp(() {
    backend = RecordingBackend();
    analytics = SdkAnalytics(
      backend,
      superProperties: const {'platform': 'ios', 'app_version': '1.0.3'},
    );
  });

  test('nothing reaches the SDK before sending is enabled', () async {
    analytics
      ..identify('u1')
      ..screen('today')
      ..signIn(SignInMethod.email)
      ..captureException(StateError('x'), null);
    await analytics.flush();
    expect(backend.calls, isEmpty, reason: 'not even set up');
    expect(analytics.enabled, isFalse);
  });

  test('enabling sets up, opts in, registers super properties and '
      'identifies the remembered user', () async {
    analytics.identify('u1');
    await analytics.setEnabled(true);
    analytics
      ..screen('project')
      ..signIn(SignInMethod.google);
    await analytics.flush();
    expect(backend.calls, [
      'setup',
      'optIn',
      'register platform=ios',
      'register app_version=1.0.3',
      'identify u1',
      'screen project',
      'capture sign_in {method: google}',
      'flush',
    ]);
  });

  test('opting out stops events and identify; opting in again resumes '
      'without a second setup', () async {
    await analytics.setEnabled(true);
    await analytics.setEnabled(false);
    analytics
      ..identify('u2')
      ..planExported()
      ..screen('settings');
    await analytics.flush();
    expect(backend.calls, ['setup', 'optIn', 'register platform=ios',
      'register app_version=1.0.3', 'optOut']);

    backend.calls.clear();
    await analytics.setEnabled(true);
    await analytics.flush();
    expect(backend.calls, [
      'optIn',
      'register platform=ios',
      'register app_version=1.0.3',
      'identify u2',
      'flush',
    ]);
  });

  test('identify is sent once per user; reset forgets the user and '
      're-registers the super properties', () async {
    await analytics.setEnabled(true);
    backend.calls.clear();
    analytics
      ..identify('u1')
      ..identify('u1')
      ..reset()
      ..signOut();
    await analytics.flush();
    expect(backend.calls, [
      'identify u1',
      'reset',
      'register platform=ios',
      'register app_version=1.0.3',
      'capture sign_out',
      'flush',
    ]);
  });

  test('exceptions are sent with fatal yes/no', () async {
    await analytics.setEnabled(true);
    backend.calls.clear();
    analytics.captureException(StateError('boom'), null, fatal: true);
    await analytics.flush();
    expect(backend.calls.first, contains('{fatal: yes}'));
  });

  test('an SDK error never reaches the app', () async {
    final failing = SdkAnalytics(_ThrowingBackend());
    await failing.setEnabled(true);
    failing.planExported();
    await failing.flush();
  });

  group('createAnalytics', () {
    test('an empty key gives the no-op service', () {
      expect(createAnalytics(apiKey: ''), isA<NoopAnalytics>());
      expect(createAnalytics(apiKey: '   '), isA<NoopAnalytics>());
    });

    test('tests run without a POSTHOG_API_KEY (no-op)', () {
      expect(posthogApiKey, isEmpty);
      expect(createAnalytics(), isA<NoopAnalytics>());
    });

    test('a key gives the consent-gated PostHog service, off at first', () {
      final a = createAnalytics(apiKey: 'phc_test');
      expect(a, isA<SdkAnalytics>());
      expect(a.enabled, isFalse);
    });

    test('EU host and super properties', () {
      expect(posthogHost, 'https://eu.i.posthog.com');
      expect(analyticsSuperProperties()['platform'], isNotEmpty);
    });
  });

  test('event helpers send small fixed property sets', () {
    final fake = FakeAnalytics()
      ..focusFinished(attended: true, minutes: 25)
      ..missedBlockChoice(MissedBlockAction.letGo)
      ..timeBlockCreated(recurrence: 'weekly', days: 3, minutes: 60);
    expect(fake.log, [
      'focus_finished {attended: yes, minutes: 25}',
      'missed_block_choice {choice: let_go}',
      'time_block_created {recurrence: weekly, days: 3, minutes: 60}',
    ]);
    expect(roundedMinutes(const Duration(minutes: 24, seconds: 31)), 25);
  });

  group('error handlers', () {
    test('report Flutter and platform errors, then chain to the previous '
        'handlers', () {
      final fake = FakeAnalytics();
      final seen = <String>[];
      final onFlutterError = analyticsFlutterErrorHandler(
        fake,
        (d) => seen.add('flutter ${d.exception}'),
      );
      final onPlatformError = analyticsPlatformErrorHandler(fake, (e, _) {
        seen.add('platform $e');
        return true;
      });

      onFlutterError(FlutterErrorDetails(exception: StateError('a')));
      onFlutterError(
        FlutterErrorDetails(exception: StateError('quiet'), silent: true),
      );
      final handled = onPlatformError(StateError('b'), StackTrace.empty);

      expect(handled, isTrue, reason: 'the previous handler decides');
      expect(
        analyticsPlatformErrorHandler(fake, null)(
          StateError('c'),
          StackTrace.empty,
        ),
        isFalse,
        reason: 'no previous handler: the engine still reports it',
      );
      fake.exceptions.removeLast();
      expect(seen, [
        'flutter Bad state: a',
        'flutter Bad state: quiet',
        'platform Bad state: b',
      ]);
      expect(fake.exceptions.map((e) => '$e'), [
        'Bad state: a',
        'Bad state: b',
      ]);
    });
  });
}

class _ThrowingBackend extends RecordingBackend {
  @override
  Future<void> setup() async => throw StateError('no network');
}
