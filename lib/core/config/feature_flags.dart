import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Compile-time switches, one per implementation-plan phase.
///
/// The Release A flags ([focusTimer], [missedBlock], [onboarding],
/// [goalHabits]) are ON by default ([FeatureFlags.releaseA]); [paywall],
/// [ai] and [rewardedAds] stay OFF unless turned on with a `--dart-define`
/// (`FF_REWARDED_ADS` for the last), so half-built work
/// can merge into main without reaching users.
///
/// Turn flags on for a local run (any of `true`, `1`, `yes`, `on`):
///
/// ```sh
/// flutter run --dart-define=FF_FOCUS_TIMER=true --dart-define=FF_AI=true
/// flutter run --dart-define=FF_ALL=true          # every flag on
/// ```
///
/// or put them in a gitignored `env/*.json` and use
/// `--dart-define-from-file=env/local.json`. A flag that is explicitly
/// off (`false`, `0`, `no`, `off`) stays off even with `FF_ALL=true`, and
/// a Release A flag can be turned off that way (e.g. `FF_ONBOARDING=false`).
///
/// [paywall] and [rewardedAds] are also controlled REMOTELY (#84, the
/// `feature-flags` Edge Function, see [RemoteFlags] and README "Feature
/// flags"): an explicit define wins, then the last server answer for this
/// account on this device, then off. The other flags are compile-time only;
/// the server never changes them.
///
/// Code reads flags through [featureFlagsProvider] (override it in tests),
/// or [FeatureFlags.current] where there is no `ref` (build flags only:
/// never the remote values).
class FeatureFlags {
  /// Phase 1: focus timer, its reminders and widget.
  final bool focusTimer;

  /// Phase 2: the missed-block path (move / shrink / let it go).
  final bool missedBlock;

  /// Onboarding.
  final bool onboarding;

  /// Phase 4: habits linked to goals.
  final bool goalHabits;

  /// Perseveo Plus (docs/PLUS.md): the free plan's one-project limit, the
  /// Plus screen's entry points (Settings, the second-project block, the
  /// week-three offer). REMOTE: OFF until the server turns it on for this
  /// platform and build (or for a tester); `FF_PAYWALL` overrides it in
  /// local runs. Even when on, the limit and the offers only apply in
  /// builds that can sell Plus (a RevenueCat key, not web). An active Plus
  /// subscription always hides ads and keeps Plus, whatever the flag.
  final bool paywall;

  /// AI features (breakdown, review).
  final bool ai;

  /// Opt-in rewarded ads that unlock a Plus feature for a day ("day pass",
  /// see `lib/features/ads/rewarded_day_pass.dart`). REMOTE like
  /// [paywall]; OFF by default.
  final bool rewardedAds;

  const FeatureFlags({
    this.focusTimer = false,
    this.missedBlock = false,
    this.onboarding = false,
    this.goalHabits = false,
    this.paywall = false,
    this.ai = false,
    this.rewardedAds = false,
  });

  /// Every flag off.
  static const off = FeatureFlags();

  /// Release A: what users get (the defaults of [FeatureFlags.resolve]).
  static const releaseA = FeatureFlags(
    focusTimer: true,
    missedBlock: true,
    onboarding: true,
    goalHabits: true,
  );

  /// Every flag on (handy in tests).
  static const all = FeatureFlags(
    focusTimer: true,
    missedBlock: true,
    onboarding: true,
    goalHabits: true,
    paywall: true,
    ai: true,
    rewardedAds: true,
  );

  /// The dart-define names, in one place.
  static const allDefine = 'FF_ALL';
  static const focusTimerDefine = 'FF_FOCUS_TIMER';
  static const missedBlockDefine = 'FF_MISSED_BLOCK';
  static const onboardingDefine = 'FF_ONBOARDING';
  static const goalHabitsDefine = 'FF_GOAL_HABITS';
  static const paywallDefine = 'FF_PAYWALL';
  static const aiDefine = 'FF_AI';
  static const rewardedAdsDefine = 'FF_REWARDED_ADS';

  /// Pure resolution from raw define values ('' = not set). An unset flag
  /// takes its [releaseA] default, or ON with [all] on.
  factory FeatureFlags.resolve({
    String all = '',
    String focusTimer = '',
    String missedBlock = '',
    String onboarding = '',
    String goalHabits = '',
    String paywall = '',
    String ai = '',
    String rewardedAds = '',
  }) {
    final allOn = _parse(all) ?? false;
    bool pick(String raw, bool byDefault) =>
        _parse(raw) ?? (allOn || byDefault);
    const d = releaseA;
    return FeatureFlags(
      focusTimer: pick(focusTimer, d.focusTimer),
      missedBlock: pick(missedBlock, d.missedBlock),
      onboarding: pick(onboarding, d.onboarding),
      goalHabits: pick(goalHabits, d.goalHabits),
      paywall: pick(paywall, d.paywall),
      ai: pick(ai, d.ai),
      rewardedAds: pick(rewardedAds, d.rewardedAds),
    );
  }

  /// Reads the `FF_*` dart-defines compiled into this build.
  factory FeatureFlags.fromEnvironment() => FeatureFlags.resolve(
    all: const String.fromEnvironment(allDefine),
    focusTimer: const String.fromEnvironment(focusTimerDefine),
    missedBlock: const String.fromEnvironment(missedBlockDefine),
    onboarding: const String.fromEnvironment(onboardingDefine),
    goalHabits: const String.fromEnvironment(goalHabitsDefine),
    paywall: const String.fromEnvironment(paywallDefine),
    ai: const String.fromEnvironment(aiDefine),
    rewardedAds: const String.fromEnvironment(rewardedAdsDefine),
  );

  /// The flags of this build (compile-time; no remote values).
  static final FeatureFlags current = FeatureFlags.fromEnvironment();

  /// A copy with the remote-controlled flags replaced.
  FeatureFlags withRemote({required bool paywall, required bool rewardedAds}) =>
      FeatureFlags(
        focusTimer: focusTimer,
        missedBlock: missedBlock,
        onboarding: onboarding,
        goalHabits: goalHabits,
        paywall: paywall,
        ai: ai,
        rewardedAds: rewardedAds,
      );

  /// `true`/`false` for a recognised value, `null` when unset or unknown.
  static bool? parseDefine(String raw) => _parse(raw);

  static bool? _parse(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'true' || '1' || 'yes' || 'on':
        return true;
      case 'false' || '0' || 'no' || 'off':
        return false;
      default:
        return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is FeatureFlags &&
      other.focusTimer == focusTimer &&
      other.missedBlock == missedBlock &&
      other.onboarding == onboarding &&
      other.goalHabits == goalHabits &&
      other.paywall == paywall &&
      other.ai == ai &&
      other.rewardedAds == rewardedAds;

  @override
  int get hashCode => Object.hash(
    focusTimer,
    missedBlock,
    onboarding,
    goalHabits,
    paywall,
    ai,
    rewardedAds,
  );

  @override
  String toString() =>
      'FeatureFlags(focusTimer: $focusTimer, missedBlock: $missedBlock, '
      'onboarding: $onboarding, goalHabits: $goalHabits, paywall: $paywall, '
      'ai: $ai, rewardedAds: $rewardedAds)';
}

/// The explicit `--dart-define` values of the remote-controlled flags, in
/// three states: `true`, `false`, or `null` = not set (then the server
/// decides). `FF_ALL=true` counts as an explicit `true` for both; an
/// explicit `FF_PAYWALL=false` / `FF_REWARDED_ADS=false` wins over
/// `FF_ALL` and over the server.
@immutable
class RemoteFlagDefines {
  final bool? paywall;
  final bool? rewardedAds;

  const RemoteFlagDefines({this.paywall, this.rewardedAds});

  /// Nothing set: the server (or its cached answer) decides.
  static const none = RemoteFlagDefines();

  /// Pure resolution from raw define values ('' = not set).
  factory RemoteFlagDefines.resolve({
    String all = '',
    String paywall = '',
    String rewardedAds = '',
  }) {
    final allOn = FeatureFlags.parseDefine(all) == true ? true : null;
    return RemoteFlagDefines(
      paywall: FeatureFlags.parseDefine(paywall) ?? allOn,
      rewardedAds: FeatureFlags.parseDefine(rewardedAds) ?? allOn,
    );
  }

  /// The defines compiled into this build.
  factory RemoteFlagDefines.fromEnvironment() => RemoteFlagDefines.resolve(
    all: const String.fromEnvironment(FeatureFlags.allDefine),
    paywall: const String.fromEnvironment(FeatureFlags.paywallDefine),
    rewardedAds: const String.fromEnvironment(FeatureFlags.rewardedAdsDefine),
  );

  static final RemoteFlagDefines current = RemoteFlagDefines.fromEnvironment();

  @override
  bool operator ==(Object other) =>
      other is RemoteFlagDefines &&
      other.paywall == paywall &&
      other.rewardedAds == rewardedAds;

  @override
  int get hashCode => Object.hash(paywall, rewardedAds);

  @override
  String toString() =>
      'RemoteFlagDefines(paywall: $paywall, rewardedAds: $rewardedAds)';
}

/// The server's answer for the remote-controlled flags (`GET
/// /feature-flags`, see `supabase/API.md`).
@immutable
class RemoteFlags {
  final bool paywall;
  final bool rewardedAds;

  const RemoteFlags({this.paywall = false, this.rewardedAds = false});

  static const off = RemoteFlags();

  /// Parses `{"paywall": bool, "rewardedAds": bool}`. Only booleans are
  /// accepted for the known keys; a missing key is off; unknown keys are
  /// ignored (the server can add flags later). Throws [FormatException]
  /// when [json] is not an object or a known key is not a boolean.
  factory RemoteFlags.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('flags is not an object');
    bool read(String key) {
      final v = json[key];
      if (v == null) return false;
      if (v is! bool) throw FormatException('$key is not a boolean');
      return v;
    }

    return RemoteFlags(
      paywall: read('paywall'),
      rewardedAds: read('rewardedAds'),
    );
  }

  Map<String, Object?> toJson() => {
    'paywall': paywall,
    'rewardedAds': rewardedAds,
  };

  @override
  bool operator ==(Object other) =>
      other is RemoteFlags &&
      other.paywall == paywall &&
      other.rewardedAds == rewardedAds;

  @override
  int get hashCode => Object.hash(paywall, rewardedAds);

  @override
  String toString() =>
      'RemoteFlags(paywall: $paywall, rewardedAds: $rewardedAds)';
}

/// Pure merge of the build flags with the remote values. For [paywall] and
/// [rewardedAds], highest first: the explicit define ([defines]), the last
/// server answer for this account ([remote], `null` = none), off. Every
/// other flag is the build's, whatever the server sends.
FeatureFlags mergeFeatureFlags(
  FeatureFlags build,
  RemoteFlagDefines defines,
  RemoteFlags? remote,
) => build.withRemote(
  paywall: defines.paywall ?? remote?.paywall ?? false,
  rewardedAds: defines.rewardedAds ?? remote?.rewardedAds ?? false,
);

/// The compile-time flags of this build; override in tests.
final buildFeatureFlagsProvider = Provider<FeatureFlags>(
  (ref) => FeatureFlags.current,
);

/// The explicit defines of the remote flags; override in tests.
final remoteFlagDefinesProvider = Provider<RemoteFlagDefines>(
  (ref) => RemoteFlagDefines.current,
);

/// The remote values for the current account on this device (`null` =
/// none yet). `null` by default (tests, web, the widget background
/// refresh); `main.dart` overrides it with the feature-flags controller
/// (`lib/features/feature_flags/feature_flags_controller.dart`), which
/// reads the per-account cache synchronously and refreshes it from the
/// server. Kept here, apart from the controller, so this file does not
/// import auth or the network (no import cycle).
final remoteFeatureFlagsProvider = Provider<RemoteFlags?>((ref) => null);

/// The feature flags in effect: the build flags merged with the remote
/// values ([mergeFeatureFlags]). Changes live when the server's answer
/// changes. Override in tests with `overrideWithValue`.
final featureFlagsProvider = Provider<FeatureFlags>(
  (ref) => mergeFeatureFlags(
    ref.watch(buildFeatureFlagsProvider),
    ref.watch(remoteFlagDefinesProvider),
    ref.watch(remoteFeatureFlagsProvider),
  ),
);
