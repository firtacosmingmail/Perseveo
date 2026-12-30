import 'dart:developer' as developer;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show PlatformException;
import 'package:purchases_flutter/purchases_flutter.dart' as rc;

import '../../core/config/env.dart';
import 'plus_constants.dart';
import 'plus_models.dart';
import 'purchases_service.dart';

/// iOS / Android: RevenueCat when this build has the platform's public SDK
/// key (`REVENUECAT_IOS_KEY` / `REVENUECAT_ANDROID_KEY`), the no-op service
/// otherwise (tests, local runs, desktop).
PurchasesService createPlatformPurchasesService() {
  final String key;
  if (Platform.isIOS) {
    key = revenueCatIosKey;
  } else if (Platform.isAndroid) {
    key = revenueCatAndroidKey;
  } else {
    key = '';
  }
  if (key.trim().isEmpty) return const NoopPurchasesService();
  return RevenueCatPurchasesService(key.trim());
}

/// [PurchasesService] on RevenueCat's `purchases_flutter`. The RevenueCat
/// user is the Supabase user id ([configure] / [logIn]); no email, name or
/// other attribute is ever sent, and device identifiers are only collected
/// when set by hand (never here).
class RevenueCatPurchasesService implements PurchasesService {
  RevenueCatPurchasesService(this._apiKey);

  final String _apiKey;
  Future<void>? _configuring;
  final _listeners = <void Function(PlusCustomer)>{};

  @override
  bool get isAvailable => true;

  @override
  Future<void> configure({String? userId}) =>
      _configuring ??= _configure(userId);

  Future<void> _configure(String? userId) async {
    if (kDebugMode) await rc.Purchases.setLogLevel(rc.LogLevel.info);
    final config = rc.PurchasesConfiguration(_apiKey)
      ..appUserID = userId
      ..deviceIdentifierCollectionMode =
          rc.DeviceIdentifierCollectionMode.manualOnly;
    await rc.Purchases.configure(config);
    rc.Purchases.addCustomerInfoUpdateListener(_onCustomerInfo);
  }

  void _onCustomerInfo(rc.CustomerInfo info) {
    final customer = mapCustomerInfo(info);
    for (final l in _listeners.toList()) {
      l(customer);
    }
  }

  @override
  void addListener(void Function(PlusCustomer customer) listener) =>
      _listeners.add(listener);

  @override
  void removeListener(void Function(PlusCustomer customer) listener) =>
      _listeners.remove(listener);

  @override
  Future<PlusCustomer> customer() async {
    await configure();
    try {
      return mapCustomerInfo(await rc.Purchases.getCustomerInfo());
    } on PlatformException catch (e) {
      throw PurchasesException(errorCode(e));
    }
  }

  @override
  Future<PlusOffering?> offering() async {
    await configure();
    try {
      final offerings = await rc.Purchases.getOfferings();
      final offering =
          offerings.getOffering(PlusIds.offering) ?? offerings.current;
      if (offering == null) return null;
      rc.Package? find(rc.Package? typed, String id) {
        if (typed != null) return typed;
        for (final p in offering.availablePackages) {
          if (p.identifier == id) return p;
        }
        return null;
      }

      final monthly = find(offering.monthly, PlusIds.monthlyPackage);
      final annual = find(offering.annual, PlusIds.annualPackage);
      final eligibility = await _introEligibility([?monthly, ?annual]);
      PlusPackage? map(rc.Package? p, PlusPeriod period) => p == null
          ? null
          : _mapPackage(p, period, eligibility[p.storeProduct.identifier]);
      final result = PlusOffering(
        monthly: map(monthly, PlusPeriod.monthly),
        annual: map(annual, PlusPeriod.annual),
      );
      _packages
        ..clear()
        ..addAll({?monthly, ?annual});
      return result.isEmpty ? null : result;
    } on PlatformException catch (e) {
      throw PurchasesException(errorCode(e));
    }
  }

  /// The SDK packages of the last [offering], to purchase by id.
  final _packages = <rc.Package>{};

  /// iOS only (Android answers "unknown"; Google Play only returns the
  /// offers the account may use, see [_mapPackage]).
  Future<Map<String, rc.IntroEligibility>> _introEligibility(
    List<rc.Package> packages,
  ) async {
    if (!Platform.isIOS || packages.isEmpty) return const {};
    try {
      return await rc.Purchases.checkTrialOrIntroductoryPriceEligibility([
        for (final p in packages) p.storeProduct.identifier,
      ]);
    } on Object catch (e) {
      developer.log('Trial eligibility check failed: $e', name: 'Plus');
      return const {};
    }
  }

  PlusPackage _mapPackage(
    rc.Package p,
    PlusPeriod period,
    rc.IntroEligibility? eligibility,
  ) {
    final product = p.storeProduct;
    return PlusPackage(
      id: p.identifier,
      period: period,
      priceString: product.priceString,
      price: product.price,
      currencyCode: product.currencyCode,
      freeTrialDays: freeTrialDays(product, eligibility?.status),
    );
  }

  @override
  Future<PurchaseOutcome> purchase(PlusPackage package) async {
    try {
      await configure();
      rc.Package? sdkPackage;
      for (final p in _packages) {
        if (p.identifier == package.id) sdkPackage = p;
      }
      if (sdkPackage == null) return const PurchaseFailed('package_not_found');
      final result = await rc.Purchases.purchase(
        rc.PurchaseParams.package(sdkPackage),
      );
      return PurchaseCompleted(mapCustomerInfo(result.customerInfo));
    } on PlatformException catch (e) {
      final code = rc.PurchasesErrorHelper.getErrorCode(e);
      if (code == rc.PurchasesErrorCode.purchaseCancelledError) {
        return const PurchaseCancelled();
      }
      return PurchaseFailed(errorCode(e));
    } on Object catch (e) {
      developer.log('Purchase failed: $e', name: 'Plus');
      return const PurchaseFailed('unknown_error');
    }
  }

  @override
  Future<PlusCustomer> restore() async {
    await configure();
    try {
      return mapCustomerInfo(await rc.Purchases.restorePurchases());
    } on PlatformException catch (e) {
      throw PurchasesException(errorCode(e));
    }
  }

  @override
  Future<PlusCustomer> logIn(String userId) async {
    await configure(userId: userId);
    try {
      final result = await rc.Purchases.logIn(userId);
      return mapCustomerInfo(result.customerInfo);
    } on PlatformException catch (e) {
      throw PurchasesException(errorCode(e));
    }
  }

  @override
  Future<void> logOut() async {
    if (_configuring == null) return;
    await _configuring;
    try {
      if (await rc.Purchases.isAnonymous) return;
      await rc.Purchases.logOut();
    } on PlatformException catch (e) {
      developer.log('RevenueCat logOut failed: ${errorCode(e)}', name: 'Plus');
    }
  }
}

/// The app's view of RevenueCat's customer info: Plus when the `plus`
/// entitlement is active (trial included).
PlusCustomer mapCustomerInfo(rc.CustomerInfo info) {
  final plus = info.entitlements.active[PlusIds.entitlement];
  if (plus == null || !plus.isActive) {
    return PlusCustomer(plusActive: false, managementUrl: info.managementURL);
  }
  final exp = plus.expirationDate;
  return PlusCustomer(
    plusActive: true,
    inTrial: plus.periodType == rc.PeriodType.trial,
    expiresAt: exp == null ? null : DateTime.tryParse(exp),
    managementUrl: info.managementURL,
  );
}

/// The free-trial length the account would get with [product], or `null`.
/// iOS: the introductory offer when it is free and the account is not
/// known to be ineligible. Android: the free phase of the default option
/// (Google Play only offers it to eligible accounts).
int? freeTrialDays(rc.StoreProduct product, rc.IntroEligibilityStatus? status) {
  if (status == rc.IntroEligibilityStatus.introEligibilityStatusIneligible ||
      status ==
          rc.IntroEligibilityStatus.introEligibilityStatusNoIntroOfferExists) {
    return null;
  }
  final intro = product.introductoryPrice;
  if (intro != null && intro.price == 0) {
    return _days(intro.periodUnit, intro.periodNumberOfUnits) *
        (intro.cycles < 1 ? 1 : intro.cycles);
  }
  final free = product.defaultOption?.freePhase?.billingPeriod;
  if (free != null) {
    return _days(free.unit, free.value) *
        (product.defaultOption?.freePhase?.billingCycleCount ?? 1);
  }
  return null;
}

int _days(rc.PeriodUnit unit, int count) => switch (unit) {
  rc.PeriodUnit.day => count,
  rc.PeriodUnit.week => count * 7,
  rc.PeriodUnit.month => count * 30,
  rc.PeriodUnit.year => count * 365,
  rc.PeriodUnit.unknown => 0,
};

/// RevenueCat's error code as fixed snake_case (`networkError` →
/// `network_error`), never the message.
String errorCode(PlatformException e) {
  final name = rc.PurchasesErrorHelper.getErrorCode(e).name;
  return name.replaceAllMapped(
    RegExp('[A-Z]'),
    (m) => '_${m[0]!.toLowerCase()}',
  );
}
