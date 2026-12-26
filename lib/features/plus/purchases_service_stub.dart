import 'purchases_service.dart';

/// Web: no purchases, everyone on the free plan.
PurchasesService createPlatformPurchasesService() =>
    const NoopPurchasesService();
