import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'plus_models.dart';
// Web never sees purchases_flutter: the stub returns the no-op service
// there; on the Dart VM the factory picks RevenueCat on iOS / Android when
// the build has that platform's key.
import 'purchases_service_stub.dart'
    if (dart.library.io) 'revenuecat_purchases_service.dart';

/// Subscriptions (docs/PLUS.md). The app only talks to this interface:
/// `RevenueCatPurchasesService` on iOS / Android builds with a RevenueCat
/// key, [NoopPurchasesService] otherwise (web, tests, local runs), and
/// `FakePurchasesService` in tests.
abstract class PurchasesService {
  /// Whether purchases work in this build. `false` means: everyone is on
  /// the free plan and the paywall says "not available in this build".
  bool get isAvailable;

  /// Starts the SDK as [userId] (the Supabase user id, never an email), or
  /// anonymously when `null`. Safe to call more than once.
  Future<void> configure({String? userId});

  /// Called with every new customer state (purchase, renewal, expiry,
  /// restore, another device), until [removeListener].
  void addListener(void Function(PlusCustomer customer) listener);
  void removeListener(void Function(PlusCustomer customer) listener);

  /// The current state (the SDK may answer from its own cache). Throws
  /// [PurchasesException] (e.g. offline with nothing cached).
  Future<PlusCustomer> customer();

  /// The Plus packages with their store prices, or `null` when the
  /// offering is missing. Throws [PurchasesException].
  Future<PlusOffering?> offering();

  /// Opens the store's purchase sheet for [package]. Never throws.
  Future<PurchaseOutcome> purchase(PlusPackage package);

  /// Restores the store account's purchases. Throws [PurchasesException].
  Future<PlusCustomer> restore();

  /// Switches to [userId] (sign-in). Returns its state.
  Future<PlusCustomer> logIn(String userId);

  /// Back to an anonymous user (sign-out, account deletion).
  Future<void> logOut();
}

/// No purchases (web, tests, builds without a RevenueCat key).
class NoopPurchasesService implements PurchasesService {
  const NoopPurchasesService();

  /// The code of every refused operation.
  static const notAvailable = 'not_available';

  @override
  bool get isAvailable => false;

  @override
  Future<void> configure({String? userId}) async {}

  @override
  void addListener(void Function(PlusCustomer customer) listener) {}

  @override
  void removeListener(void Function(PlusCustomer customer) listener) {}

  @override
  Future<PlusCustomer> customer() async => PlusCustomer.free;

  @override
  Future<PlusOffering?> offering() async => null;

  @override
  Future<PurchaseOutcome> purchase(PlusPackage package) async =>
      const PurchaseFailed(notAvailable);

  @override
  Future<PlusCustomer> restore() async =>
      throw const PurchasesException(notAvailable);

  @override
  Future<PlusCustomer> logIn(String userId) async => PlusCustomer.free;

  @override
  Future<void> logOut() async {}
}

/// The purchases service of this build; override in tests.
final purchasesServiceProvider = Provider<PurchasesService>(
  (ref) => createPlatformPurchasesService(),
);
