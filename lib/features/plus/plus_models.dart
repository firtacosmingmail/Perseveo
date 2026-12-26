/// App-side models for Perseveo Plus (docs/PLUS.md). The app never touches
/// RevenueCat's types outside `revenuecat_purchases_service.dart`, so tests
/// and the no-op service need no SDK.
library;

/// What RevenueCat says about the signed-in account's Plus entitlement.
class PlusCustomer {
  /// The `plus` entitlement is active (a paid period or the free trial).
  final bool plusActive;

  /// The active period is the free trial.
  final bool inTrial;

  /// When the active period ends (renews or lapses); `null` when unknown.
  final DateTime? expiresAt;

  /// The store's subscription management page, when RevenueCat knows it.
  final String? managementUrl;

  const PlusCustomer({
    required this.plusActive,
    this.inTrial = false,
    this.expiresAt,
    this.managementUrl,
  });

  /// No Plus.
  static const free = PlusCustomer(plusActive: false);

  Map<String, Object?> toJson() => {
    'plus': plusActive,
    'trial': inTrial,
    'expiresAt': expiresAt?.toUtc().toIso8601String(),
    'managementUrl': managementUrl,
  };

  static PlusCustomer? fromJson(Object? json) {
    if (json is! Map) return null;
    final plus = json['plus'];
    if (plus is! bool) return null;
    final exp = json['expiresAt'];
    return PlusCustomer(
      plusActive: plus,
      inTrial: json['trial'] == true,
      expiresAt: exp is String ? DateTime.tryParse(exp) : null,
      managementUrl: json['managementUrl'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlusCustomer &&
      other.plusActive == plusActive &&
      other.inTrial == inTrial &&
      other.expiresAt == expiresAt &&
      other.managementUrl == managementUrl;

  @override
  int get hashCode => Object.hash(plusActive, inTrial, expiresAt, managementUrl);

  @override
  String toString() =>
      'PlusCustomer(plus: $plusActive, trial: $inTrial, expiresAt: $expiresAt)';
}

/// How often a Plus package renews.
enum PlusPeriod { monthly, annual }

/// One package of the Plus offering, with its store-localised price.
class PlusPackage {
  /// The RevenueCat package identifier (`$rc_monthly`, `$rc_annual`).
  final String id;
  final PlusPeriod period;

  /// The store's formatted price, e.g. `€2.99` (never built by the app).
  final String priceString;

  /// The price as a number, in [currencyCode]; only used to compute the
  /// yearly saving.
  final double price;
  final String currencyCode;

  /// Days of free trial this account would get with this package (the
  /// store's introductory offer); `null` when there is none or the account
  /// is not eligible.
  final int? freeTrialDays;

  const PlusPackage({
    required this.id,
    required this.period,
    required this.priceString,
    required this.price,
    required this.currencyCode,
    this.freeTrialDays,
  });

  bool get hasFreeTrial => (freeTrialDays ?? 0) > 0;
}

/// The packages the paywall offers.
class PlusOffering {
  final PlusPackage? monthly;
  final PlusPackage? annual;

  const PlusOffering({this.monthly, this.annual});

  bool get isEmpty => monthly == null && annual == null;

  List<PlusPackage> get packages => [?annual, ?monthly];

  /// How much cheaper a year of [annual] is than twelve months of
  /// [monthly], in whole percent (rounded down), or `null` when it can't be
  /// computed (a package missing, other currencies, no saving).
  int? get annualSavingPercent {
    final m = monthly;
    final a = annual;
    if (m == null || a == null) return null;
    if (m.currencyCode != a.currencyCode || m.price <= 0) return null;
    final saving = (1 - a.price / (m.price * 12)) * 100;
    if (saving < 1) return null;
    return saving.floor();
  }
}

/// The result of a purchase attempt.
sealed class PurchaseOutcome {
  const PurchaseOutcome();
}

/// Bought (or the trial started): [customer] is the updated state.
final class PurchaseCompleted extends PurchaseOutcome {
  final PlusCustomer customer;

  const PurchaseCompleted(this.customer);
}

/// The user closed the store sheet.
final class PurchaseCancelled extends PurchaseOutcome {
  const PurchaseCancelled();
}

/// The purchase failed; [code] is a fixed snake_case error code (never a
/// message), e.g. `network_error`, `store_problem`, `not_available`.
final class PurchaseFailed extends PurchaseOutcome {
  final String code;

  const PurchaseFailed(this.code);
}

/// Thrown by the purchases service for an operation that failed (load the
/// offering, restore). [code] as in [PurchaseFailed].
class PurchasesException implements Exception {
  final String code;

  const PurchasesException(this.code);

  @override
  String toString() => 'PurchasesException($code)';
}
