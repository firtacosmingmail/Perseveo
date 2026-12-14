import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:flutter/foundation.dart';

import 'analytics.dart';

/// Reports Flutter framework errors (`FlutterError.onError`) and uncaught
/// Dart errors (`PlatformDispatcher.instance.onError`) as `$exception`
/// events, then hands them to the handlers that were there before (by
/// default: print the error / let the engine report it). Nothing is sent
/// while analytics is disabled (the service drops it).
///
/// Call once, after `WidgetsFlutterBinding.ensureInitialized()`.
void installAnalyticsErrorHandlers(Analytics analytics) {
  final platform = PlatformDispatcher.instance;
  FlutterError.onError = analyticsFlutterErrorHandler(
    analytics,
    FlutterError.onError,
  );
  platform.onError = analyticsPlatformErrorHandler(analytics, platform.onError);
}

/// A `FlutterError.onError` that reports [details] (unless silent), then
/// calls [previous] (or `FlutterError.presentError`).
FlutterExceptionHandler analyticsFlutterErrorHandler(
  Analytics analytics,
  FlutterExceptionHandler? previous,
) => (details) {
  if (!details.silent) {
    analytics.captureException(details.exception, details.stack);
  }
  (previous ?? FlutterError.presentError).call(details);
};

/// A `PlatformDispatcher.onError` that reports the error as fatal, then
/// lets [previous] decide whether it was handled (default: not handled, so
/// the engine still reports it).
ErrorCallback analyticsPlatformErrorHandler(
  Analytics analytics,
  ErrorCallback? previous,
) => (error, stack) {
  analytics.captureException(error, stack, fatal: true);
  return previous?.call(error, stack) ?? false;
};
