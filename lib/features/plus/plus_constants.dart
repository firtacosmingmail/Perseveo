/// Perseveo Plus identifiers, in ONE place (docs/PLUS.md). They must match
/// the RevenueCat project and the two stores exactly.
abstract final class PlusIds {
  /// The RevenueCat entitlement that unlocks Plus (trial included).
  static const entitlement = 'plus';

  /// The RevenueCat offering the paywall shows. Falls back to the
  /// offering marked "current" in RevenueCat when this one is missing.
  static const offering = 'default';

  /// RevenueCat package identifiers inside [offering]: RevenueCat's
  /// standard "Monthly" and "Annual" package types.
  static const monthlyPackage = r'$rc_monthly';
  static const annualPackage = r'$rc_annual';

  /// Store product ids, the same in App Store Connect and Google Play
  /// (lowercase letters, digits and underscores fit both stores' rules).
  /// On Google Play each is a subscription with one base plan
  /// ([playMonthlyBasePlan] / [playYearlyBasePlan]); RevenueCat shows them
  /// there as `perseveo_plus_monthly:monthly` and
  /// `perseveo_plus_yearly:yearly`.
  static const monthlyProduct = 'perseveo_plus_monthly';
  static const yearlyProduct = 'perseveo_plus_yearly';

  /// Google Play base plan ids (lowercase letters, digits and hyphens).
  static const playMonthlyBasePlan = 'monthly';
  static const playYearlyBasePlan = 'yearly';

  /// Google Play offer id of the 2-week free trial on each base plan.
  static const playTrialOffer = 'free-trial-2w';

  /// App Store subscription group (reference name).
  static const appStoreGroup = 'Perseveo Plus';
}

/// Store links for Plus (Terms and Privacy are in `PerseveoLinks`).
abstract final class PlusLinks {
  /// Store subscription management pages, used when RevenueCat gives no
  /// management URL.
  static const appStoreSubscriptions =
      'https://apps.apple.com/account/subscriptions';
  static const playSubscriptions =
      'https://play.google.com/store/account/subscriptions'
      '?package=ro.csm.perseveo';
}
