import 'dart:async';

import 'plus_constants.dart';
import 'plus_models.dart';
import 'purchases_service.dart';

/// A scriptable [PurchasesService] for tests: set [current], [offeringResult]
/// and [nextPurchase] / [restoreResult], and read what the app called.
class FakePurchasesService implements PurchasesService {
  FakePurchasesService({
    this.available = true,
    PlusCustomer customer = PlusCustomer.free,
    this.offeringResult,
    this.offeringError,
    this.customerError,
  }) : current = customer;

  bool available;

  /// What [customer] answers (and what [emit] pushes).
  PlusCustomer current;

  /// What [offering] answers; [offeringError] makes it throw.
  PlusOffering? offeringResult;
  String? offeringError;

  /// Makes [customer] throw (offline with nothing cached).
  String? customerError;

  /// When set, [offering] waits for it (to see the loading state).
  Completer<void>? offeringGate;

  /// What the next [purchase] returns; default: completed with Plus.
  PurchaseOutcome? nextPurchase;

  /// When set, [purchase] waits for it.
  Completer<void>? purchaseGate;

  /// What [restore] returns; [restoreError] makes it throw.
  PlusCustomer? restoreResult;
  String? restoreError;

  final configuredAs = <String?>[];
  final loggedIn = <String>[];
  int logOuts = 0;
  final purchased = <String>[];
  int restores = 0;
  final _listeners = <void Function(PlusCustomer)>{};

  /// Pushes [customer] to the listeners, as the SDK's customer-info
  /// listener does after a renewal, expiry or a purchase elsewhere.
  void emit(PlusCustomer customer) {
    current = customer;
    for (final l in _listeners.toList()) {
      l(customer);
    }
  }

  int get listenerCount => _listeners.length;

  @override
  bool get isAvailable => available;

  @override
  Future<void> configure({String? userId}) async => configuredAs.add(userId);

  @override
  void addListener(void Function(PlusCustomer customer) listener) =>
      _listeners.add(listener);

  @override
  void removeListener(void Function(PlusCustomer customer) listener) =>
      _listeners.remove(listener);

  @override
  Future<PlusCustomer> customer() async {
    final error = customerError;
    if (error != null) throw PurchasesException(error);
    return current;
  }

  @override
  Future<PlusOffering?> offering() async {
    await offeringGate?.future;
    final error = offeringError;
    if (error != null) throw PurchasesException(error);
    return offeringResult;
  }

  @override
  Future<PurchaseOutcome> purchase(PlusPackage package) async {
    purchased.add(package.id);
    await purchaseGate?.future;
    final outcome =
        nextPurchase ??
        PurchaseCompleted(
          PlusCustomer(plusActive: true, inTrial: package.hasFreeTrial),
        );
    if (outcome is PurchaseCompleted) emit(outcome.customer);
    return outcome;
  }

  @override
  Future<PlusCustomer> restore() async {
    restores++;
    final error = restoreError;
    if (error != null) throw PurchasesException(error);
    final result = restoreResult ?? current;
    emit(result);
    return result;
  }

  @override
  Future<PlusCustomer> logIn(String userId) async {
    loggedIn.add(userId);
    return current;
  }

  @override
  Future<void> logOut() async => logOuts++;
}

/// The store prices of the launch (USD), with the 2-week trial on both.
const samplePlusOffering = PlusOffering(
  monthly: PlusPackage(
    id: PlusIds.monthlyPackage,
    period: PlusPeriod.monthly,
    priceString: r'$2.99',
    price: 2.99,
    currencyCode: 'USD',
    freeTrialDays: 14,
  ),
  annual: PlusPackage(
    id: PlusIds.annualPackage,
    period: PlusPeriod.annual,
    priceString: r'$29.99',
    price: 29.99,
    currencyCode: 'USD',
    freeTrialDays: 14,
  ),
);
