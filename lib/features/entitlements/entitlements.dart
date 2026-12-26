import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/feature_flags.dart';
import '../plus/plus_status.dart';
import '../plus/purchases_service.dart';

/// The subscription plan an account is on. Pro (AI) is on hold: nothing
/// maps to it yet.
enum Plan { free, plus, pro }

/// What the signed-in account may use. The app reads features from here
/// rather than checking the [plan] directly, so the mapping from a plan to
/// its features stays in one place (docs/PLUS.md "Plans").
class Entitlements {
  final Plan plan;

  /// How many projects may be active (not archived) at once; `null` means
  /// no limit.
  final int? maxActiveProjects;

  /// AI breakdown of a goal into steps (Pro, on hold).
  final bool aiBreakdown;

  /// AI weekly review (Pro, on hold).
  final bool aiReview;

  /// Whether this account sees ads. Free accounts do; Plus doesn't.
  final bool showAds;

  const Entitlements({
    required this.plan,
    required this.maxActiveProjects,
    required this.aiBreakdown,
    required this.aiReview,
    required this.showAds,
  });

  /// The free plan: one active project, ads shown.
  static const free = Entitlements(
    plan: Plan.free,
    maxActiveProjects: 1,
    aiBreakdown: false,
    aiReview: false,
    showAds: true,
  );

  /// Perseveo Plus (trial included): unlimited projects, no ads.
  static const plus = Entitlements(
    plan: Plan.plus,
    maxActiveProjects: null,
    aiBreakdown: false,
    aiReview: false,
    showAds: false,
  );

  /// The free plan while Plus can't be bought in this build (the paywall
  /// flag is off, or no purchases: web, no RevenueCat key): no project
  /// limit, ads shown. Nobody is limited without a way to upgrade.
  static const freeWithoutPlus = Entitlements(
    plan: Plan.free,
    maxActiveProjects: null,
    aiBreakdown: false,
    aiReview: false,
    showAds: true,
  );

  /// True when having [count] active projects is within the limit.
  bool canHaveActiveProjects(int count) =>
      maxActiveProjects == null || count <= maxActiveProjects!;

  /// True when one more project may become active while [activeCount] are.
  bool canAddActiveProject(int activeCount) =>
      canHaveActiveProjects(activeCount + 1);

  @override
  bool operator ==(Object other) =>
      other is Entitlements &&
      other.plan == plan &&
      other.maxActiveProjects == maxActiveProjects &&
      other.aiBreakdown == aiBreakdown &&
      other.aiReview == aiReview &&
      other.showAds == showAds;

  @override
  int get hashCode =>
      Object.hash(plan, maxActiveProjects, aiBreakdown, aiReview, showAds);

  @override
  String toString() =>
      'Entitlements(plan: ${plan.name}, maxActiveProjects: $maxActiveProjects, '
      'aiBreakdown: $aiBreakdown, aiReview: $aiReview, showAds: $showAds)';
}

/// The plan's features for the given state (pure, see [entitlementsProvider]).
Entitlements entitlementsFor({
  required bool plusActive,
  required bool paywallEnabled,
  required bool purchasesAvailable,
}) {
  if (plusActive) return Entitlements.plus;
  return paywallEnabled && purchasesAvailable
      ? Entitlements.free
      : Entitlements.freeWithoutPlus;
}

/// Whether Plus can be offered in this build: `FeatureFlags.paywall` on and
/// a purchases service that works (not web, a RevenueCat key).
final plusOfferedProvider = Provider<bool>(
  (ref) =>
      ref.watch(featureFlagsProvider).paywall &&
      ref.watch(purchasesServiceProvider).isAvailable,
);

/// The current account's entitlements, from RevenueCat's `plus`
/// entitlement ([plusControllerProvider], live and cached). Override in
/// tests to simulate a plan.
final entitlementsProvider = Provider<Entitlements>(
  (ref) => entitlementsFor(
    plusActive: ref.watch(plusControllerProvider).isPlus,
    paywallEnabled: ref.watch(featureFlagsProvider).paywall,
    purchasesAvailable: ref.watch(purchasesServiceProvider).isAvailable,
  ),
);
