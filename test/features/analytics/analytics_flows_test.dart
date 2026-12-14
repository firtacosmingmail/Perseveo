import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/data/remote/fake_auth_api.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/analytics/focus_analytics.dart';
import 'package:habit_quest/features/auth/auth_providers.dart';
import 'package:habit_quest/features/auth/session_store.dart';

import '../focus/focus_test_helpers.dart';

final t0 = DateTime.utc(2026, 10, 7, 9);

void main() {
  group('auth events', () {
    late FakeAnalytics analytics;
    late FakeAuthApi api;
    late ProviderContainer c;

    setUp(() async {
      analytics = FakeAnalytics();
      api = FakeAuthApi(now: () => t0)..addUser('hero@example.com', 'secret1');
      c = ProviderContainer(
        overrides: [
          authApiProvider.overrideWithValue(api),
          sessionStoreProvider.overrideWithValue(InMemorySessionStore()),
          clockProvider.overrideWithValue(() => t0),
          analyticsProvider.overrideWithValue(analytics),
        ],
      );
      c.listen(authControllerProvider, (_, _) {});
      await pumpEventQueue();
    });

    tearDown(() => c.dispose());

    test('email sign-in identifies by the user id only, then sign_in; '
        'sign-out sends sign_out and resets', () async {
      final ctrl = c.read(authControllerProvider.notifier);
      await ctrl.login(email: 'hero@example.com', password: 'secret1');
      final userId = ctrl.session!.user.id;
      expect(analytics.identified, [userId]);
      expect(analytics.identified.single, isNot(contains('@')));
      expect(analytics.log, ['sign_in {method: email}']);

      await ctrl.logout();
      expect(analytics.names.last, 'sign_out');
      expect(analytics.resets, 1);
      expect(analytics.userId, isNull);
    });

    test('sign-up sends sign_up (email)', () async {
      await c
          .read(authControllerProvider.notifier)
          .register(email: 'new@example.com', password: 'abcdef');
      expect(analytics.names, ['sign_up']);
      expect(analytics.last('sign_up'), {'method': 'email'});
    });

    test('Google and Apple sign-in send their method', () async {
      final ctrl = c.read(authControllerProvider.notifier);
      await ctrl.signInWithCredential(
        const OAuthCredential(provider: OAuthProvider.google, idToken: 'g'),
      );
      await ctrl.logout();
      await ctrl.signInWithCredential(
        const OAuthCredential(provider: OAuthProvider.apple, idToken: 'a'),
      );
      expect(
        [
          for (final e in analytics.events)
            if (e.name == 'sign_in') e.properties['method'],
        ],
        ['google', 'apple'],
      );
    });

    test('the re-login after a password change is not a sign-in', () async {
      await c
          .read(authControllerProvider.notifier)
          .login(email: 'hero@example.com', password: 'secret1', track: false);
      expect(analytics.events, isEmpty);
    });

    test('account deletion sign-out resets the user', () async {
      final ctrl = c.read(authControllerProvider.notifier);
      await ctrl.login(email: 'hero@example.com', password: 'secret1');
      await ctrl.signOutAfterAccountDeletion();
      expect(analytics.resets, 1);
      expect(analytics.names, isNot(contains('sign_out')));
    });
  });

  group('focus events', () {
    test('started, finished (attended, rounded minutes) and abandoned; '
        'no free text', () async {
      final h = FocusHarness();
      final analytics = FakeAnalytics();
      final f = FocusAnalytics(service: h.focus, analytics: analytics);
      addTearDown(f.dispose);

      await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      h.clock.advance(const Duration(minutes: 59, seconds: 40));
      await h.focus.finish();
      await h.focus.start(timeBlockId: 'b2', date: focusMonday);
      h.clock.advance(const Duration(minutes: 4, seconds: 10));
      await h.focus.abandon();
      await pumpEventQueue();

      expect(analytics.log, [
        'focus_started {planned_minutes: 60}',
        'focus_finished {attended: yes, minutes: 60}',
        'focus_started {planned_minutes: 30}',
        'focus_abandoned {minutes: 4}',
      ]);
    });

    test('a short finish is not attended', () async {
      final h = FocusHarness();
      final analytics = FakeAnalytics();
      final f = FocusAnalytics(service: h.focus, analytics: analytics);
      addTearDown(f.dispose);

      await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      h.clock.advance(const Duration(minutes: 5));
      await h.focus.finish();
      await pumpEventQueue();

      expect(analytics.last('focus_finished'), {
        'attended': 'no',
        'minutes': 5,
      });
    });
  });
}
