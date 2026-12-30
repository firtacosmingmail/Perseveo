import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/data/remote/api_exception.dart';
import 'package:habit_quest/data/remote/fake_auth_api.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/auth/auth_providers.dart';
import 'package:habit_quest/features/auth/oauth/fake_oauth_sign_in.dart';
import 'package:habit_quest/features/auth/session_store.dart';
import 'package:habit_quest/features/feature_flags/feature_flags_controller.dart';

import '../../helpers/test_app.dart';
import 'fake_feature_flags_api.dart';

const _on = RemoteFlags(paywall: true, rewardedAds: true);
const _paywallOnly = RemoteFlags(paywall: true);

/// Lets the controller's microtasks and fake answers finish.
Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _Harness {
  final ProviderContainer c;
  final FakeFeatureFlagsApi api;
  final FeatureFlagsCache cache;
  final FakeAuthApi auth;
  DateTime now;

  _Harness(this.c, this.api, this.cache, this.auth, this.now);

  FeatureFlags get flags => c.read(featureFlagsProvider);
  FeatureFlagsController get controller =>
      c.read(featureFlagsControllerProvider.notifier);
  AuthController get authController => c.read(authControllerProvider.notifier);
}

/// The app's wiring (main.dart): remoteFeatureFlagsProvider follows the
/// controller. Signed in as `test-user` unless [signedIn] is false.
_Harness _harness({
  FakeFeatureFlagsApi? api,
  FeatureFlagsCache? cache,
  bool signedIn = true,
  String? platform = 'ios',
  int? build = 42,
  FeatureFlags buildFlags = FeatureFlags.releaseA,
  RemoteFlagDefines defines = RemoteFlagDefines.none,
  List<Override> extra = const [],
}) {
  final a = api ?? FakeFeatureFlagsApi();
  final store = cache ?? FeatureFlagsCache(MemoryStringStore());
  final auth = FakeAuthApi();
  late _Harness h;
  final c = ProviderContainer(
    overrides: [
      if (signedIn)
        ...signedInOverrides(authApi: auth)
      else ...[
        authApiProvider.overrideWithValue(auth),
        sessionStoreProvider.overrideWithValue(InMemorySessionStore()),
      ],
      oauthSignInProvider.overrideWithValue(FakeOAuthSignIn()),
      featureFlagsApiProvider.overrideWithValue(a),
      featureFlagsCacheProvider.overrideWithValue(store),
      featureFlagsPlatformProvider.overrideWithValue(platform),
      appBuildNumberProvider.overrideWithValue(() async => build),
      buildFeatureFlagsProvider.overrideWithValue(buildFlags),
      remoteFlagDefinesProvider.overrideWithValue(defines),
      clockProvider.overrideWithValue(() => h.now),
      remoteFeatureFlagsProvider.overrideWith(
        (ref) => ref.watch(featureFlagsControllerProvider),
      ),
      ...extra,
    ],
  );
  addTearDown(c.dispose);
  h = _Harness(c, a, store, auth, DateTime(2027, 1, 5, 9));
  // FeatureFlagsBootstrap keeps it alive in the app.
  c.listen(featureFlagsControllerProvider, (_, _) {});
  return h;
}

Future<FeatureFlagsCache> _cacheOf(String owner, RemoteFlags flags) async {
  final cache = FeatureFlagsCache(MemoryStringStore());
  await cache.save(owner, flags);
  return cache;
}

void main() {
  group('RemoteFlagDefines (three states)', () {
    test('unset or empty → null; true / false are explicit', () {
      expect(RemoteFlagDefines.resolve(), RemoteFlagDefines.none);
      expect(
        RemoteFlagDefines.resolve(paywall: ' ', rewardedAds: 'maybe'),
        RemoteFlagDefines.none,
      );
      expect(
        RemoteFlagDefines.resolve(paywall: 'true', rewardedAds: 'false'),
        const RemoteFlagDefines(paywall: true, rewardedAds: false),
      );
    });

    test('FF_ALL=true sets both; an explicit false still wins', () {
      expect(
        RemoteFlagDefines.resolve(all: 'true', rewardedAds: 'off'),
        const RemoteFlagDefines(paywall: true, rewardedAds: false),
      );
      expect(RemoteFlagDefines.resolve(all: 'false'), RemoteFlagDefines.none);
    });
  });

  group('mergeFeatureFlags (which value wins)', () {
    const build = FeatureFlags.releaseA;

    test('explicit define > cached server answer > off', () {
      // Nothing known: off.
      expect(
        mergeFeatureFlags(build, RemoteFlagDefines.none, null).paywall,
        isFalse,
      );
      // Server answer.
      expect(
        mergeFeatureFlags(build, RemoteFlagDefines.none, _paywallOnly).paywall,
        isTrue,
      );
      // An explicit false beats the server's true.
      expect(
        mergeFeatureFlags(
          build,
          const RemoteFlagDefines(paywall: false, rewardedAds: false),
          _on,
        ),
        build,
      );
      // An explicit true beats the server's false (and no answer).
      const on = RemoteFlagDefines(paywall: true, rewardedAds: true);
      expect(mergeFeatureFlags(build, on, RemoteFlags.off).paywall, isTrue);
      expect(mergeFeatureFlags(build, on, null).rewardedAds, isTrue);
    });

    test('compile-time flags are never changed by the server', () {
      for (final b in [FeatureFlags.off, FeatureFlags.releaseA]) {
        final merged = mergeFeatureFlags(b, RemoteFlagDefines.none, _on);
        expect(merged.focusTimer, b.focusTimer);
        expect(merged.missedBlock, b.missedBlock);
        expect(merged.onboarding, b.onboarding);
        expect(merged.goalHabits, b.goalHabits);
        expect(merged.ai, b.ai);
        expect(merged.paywall, isTrue);
        expect(merged.rewardedAds, isTrue);
      }
      // Build flags of paywall are ignored without a define: the server
      // (or off) decides.
      expect(
        mergeFeatureFlags(
          FeatureFlags.all,
          RemoteFlagDefines.none,
          null,
        ).paywall,
        isFalse,
      );
    });
  });

  group('RemoteFlags.fromJson', () {
    test('booleans only; missing → off; unknown keys ignored', () {
      expect(
        RemoteFlags.fromJson({'paywall': true, 'focusTimer': false, 'x': 1}),
        _paywallOnly,
      );
      expect(RemoteFlags.fromJson(<String, Object?>{}), RemoteFlags.off);
    });

    test('malformed answers throw', () {
      expect(() => RemoteFlags.fromJson(null), throwsFormatException);
      expect(() => RemoteFlags.fromJson([true]), throwsFormatException);
      expect(
        () => RemoteFlags.fromJson({'paywall': 'true'}),
        throwsFormatException,
      );
      expect(() => RemoteFlags.fromJson({'paywall': 1}), throwsFormatException);
    });
  });

  group('FeatureFlagsCache', () {
    test('answers only for its owner; save by another owner clears', () async {
      final cache = await _cacheOf('user-a', _on);
      expect(cache.read('user-a'), _on);
      expect(cache.read('user-b'), isNull);
      await cache.save('user-b', RemoteFlags.off);
      expect(cache.read('user-a'), isNull);
      expect(cache.read('user-b'), RemoteFlags.off);
    });
  });

  group('FeatureFlagsController', () {
    test('first launch offline → off', () async {
      final h = _harness(
        api: FakeFeatureFlagsApi()
          ..error = const ApiException(code: 'network_error', message: 'x'),
      );
      expect(h.flags.paywall, isFalse);
      await _settle();
      expect(h.flags.paywall, isFalse);
      expect(h.flags.rewardedAds, isFalse);
      expect(h.api.calls, ['ios/42']);
    });

    test('later offline launch → the last value, on the first read', () async {
      final h = _harness(
        cache: await _cacheOf('test-user', _paywallOnly),
        api: FakeFeatureFlagsApi()
          ..error = const ApiException(code: 'network_error', message: 'x'),
      );
      // Synchronously, before any network answer.
      expect(h.flags.paywall, isTrue);
      await _settle();
      expect(h.flags.paywall, isTrue);
    });

    test('a server answer applies live and is cached', () async {
      final h = _harness(api: FakeFeatureFlagsApi(answer: _on));
      expect(h.flags.paywall, isFalse);
      await _settle();
      expect(h.flags.paywall, isTrue);
      expect(h.flags.rewardedAds, isTrue);
      expect(h.cache.read('test-user'), _on);
    });

    test('sends the platform and the build number', () async {
      final h = _harness(platform: 'android', build: 7);
      await _settle();
      expect(h.api.calls, ['android/7']);
    });

    test('web / other platforms never fetch and stay off', () async {
      final h = _harness(
        platform: null,
        cache: await _cacheOf('test-user', _on),
        api: FakeFeatureFlagsApi(answer: _on),
      );
      await _settle();
      expect(h.api.calls, isEmpty);
      expect(h.flags.paywall, isFalse);
    });

    test('no build number: no fetch, the cache stays', () async {
      final h = _harness(
        build: null,
        cache: await _cacheOf('test-user', _paywallOnly),
      );
      await _settle();
      expect(h.api.calls, isEmpty);
      expect(h.flags.paywall, isTrue);
    });

    test('failures and malformed answers keep the cached value', () async {
      for (final error in <Object>[
        const ApiException(status: 500, code: 'internal_error', message: 'x'),
        const ApiException(status: 401, code: 'unauthorized', message: 'x'),
        const FormatException('flags is not an object'),
        StateError('anything'),
      ]) {
        final h = _harness(
          cache: await _cacheOf('test-user', _paywallOnly),
          api: FakeFeatureFlagsApi()..error = error,
        );
        await _settle();
        expect(h.flags.paywall, isTrue, reason: '$error');
        expect(h.cache.read('test-user'), _paywallOnly);
      }
    });

    test('explicit defines win over the server, both ways', () async {
      final off = _harness(
        api: FakeFeatureFlagsApi(answer: _on),
        defines: const RemoteFlagDefines(paywall: false),
      );
      await _settle();
      expect(off.flags.paywall, isFalse);
      expect(off.flags.rewardedAds, isTrue);

      final on = _harness(
        api: FakeFeatureFlagsApi(),
        defines: const RemoteFlagDefines(paywall: true),
      );
      await _settle();
      expect(on.flags.paywall, isTrue);
    });

    test('the server never changes the compile-time flags', () async {
      final h = _harness(
        api: FakeFeatureFlagsApi(answer: _on),
        buildFlags: FeatureFlags.off,
      );
      await _settle();
      expect(
        h.flags,
        FeatureFlags.off.withRemote(paywall: true, rewardedAds: true),
      );
    });

    test('resume fetches are limited to one per 5 minutes', () async {
      final h = _harness();
      await _settle();
      expect(h.api.calls, hasLength(1));
      await h.controller.onResume();
      h.now = h.now.add(const Duration(minutes: 4));
      await h.controller.onResume();
      expect(h.api.calls, hasLength(1));
      h.now = h.now.add(const Duration(minutes: 1));
      h.api.answer = _paywallOnly;
      await h.controller.onResume();
      expect(h.api.calls, hasLength(2));
      expect(h.flags.paywall, isTrue);
    });

    test('a user change always fetches, even right after a fetch', () async {
      final h = _harness();
      await _settle();
      expect(h.api.calls, hasLength(1));
      await h.authController.logout();
      await _settle();
      expect(h.api.calls, hasLength(2));
      h.auth.addUser('b@example.com', 'secret123');
      await h.authController.login(
        email: 'b@example.com',
        password: 'secret123',
      );
      await _settle();
      expect(h.api.calls, hasLength(3));
    });

    test('tester A signs out, B signs in: B never sees A\'s value', () async {
      final h = _harness(api: FakeFeatureFlagsApi(answer: _paywallOnly));
      await _settle();
      expect(h.flags.paywall, isTrue); // A is a tester.

      h.api.answer = RemoteFlags.off;
      h.api.error = const ApiException(code: 'network_error', message: 'x');
      await h.authController.logout();
      // Dropped at once, before (and whatever) the server answers.
      expect(h.flags.paywall, isFalse);
      await _settle();
      expect(h.flags.paywall, isFalse);
      expect(h.cache.read('test-user'), isNull);

      h.auth.addUser('b@example.com', 'secret123');
      await h.authController.login(
        email: 'b@example.com',
        password: 'secret123',
      );
      expect(h.flags.paywall, isFalse);
      await _settle();
      expect(h.flags.paywall, isFalse);
    });

    test('A\'s late answer is ignored after B signed in', () async {
      final api = FakeFeatureFlagsApi()..hold = true;
      final h = _harness(api: api);
      await _settle();
      final aFetch = api.pending.single;

      h.auth.addUser('b@example.com', 'secret123');
      await h.authController.logout();
      await h.authController.login(
        email: 'b@example.com',
        password: 'secret123',
      );
      await _settle();
      // A's (tester) answer arrives after the switch: ignored.
      aFetch.answer(_paywallOnly);
      await _settle();
      expect(h.flags.paywall, isFalse);
      final bOwner =
          (h.c.read(authControllerProvider) as SignedIn).session.user.id;
      expect(h.cache.read(bOwner), isNull);
      expect(h.cache.read('test-user'), isNull);

      // B's own answer applies.
      api.pending.last.answer(RemoteFlags.off);
      await _settle();
      expect(h.flags.paywall, isFalse);
      expect(h.cache.read(bOwner), RemoteFlags.off);
    });

    test('an older answer never overwrites a newer one', () async {
      final api = FakeFeatureFlagsApi()..hold = true;
      final h = _harness(api: api);
      await _settle();
      h.now = h.now.add(const Duration(minutes: 6));
      unawaited(h.controller.onResume());
      await _settle();
      expect(api.pending, hasLength(2));
      api.pending[1].answer(RemoteFlags.off);
      await _settle();
      api.pending[0].answer(_paywallOnly);
      await _settle();
      expect(h.flags.paywall, isFalse);
    });

    test(
      'signed out: fetches without a user and caches as signed-out',
      () async {
        final h = _harness(
          signedIn: false,
          api: FakeFeatureFlagsApi(answer: _on),
        );
        await _settle();
        expect(h.api.calls, ['ios/42']);
        expect(h.flags.paywall, isTrue);
        expect(h.cache.owner, FeatureFlagsCache.anonymousOwner);
      },
    );
  });

  test('without the main.dart wiring, featureFlagsProvider = build flags', () {
    final c = ProviderContainer(
      overrides: [
        buildFeatureFlagsProvider.overrideWithValue(FeatureFlags.releaseA),
        remoteFlagDefinesProvider.overrideWithValue(RemoteFlagDefines.none),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(featureFlagsProvider), FeatureFlags.releaseA);
  });
}
