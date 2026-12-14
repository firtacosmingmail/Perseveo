import 'package:flutter/foundation.dart';

import 'analytics.dart';

/// The analytics SDK seen by [SdkAnalytics]: `PostHogBackend` in the app, a
/// recording fake in tests. Methods may throw; [SdkAnalytics] catches.
abstract interface class AnalyticsBackend {
  /// Starts the SDK. Called once, the first time sending is enabled, so an
  /// app that never gets consent never starts it (no network, no storage).
  Future<void> setup();

  Future<void> optIn();
  Future<void> optOut();
  Future<void> register(String key, Object value);
  Future<void> capture(String event, Map<String, Object> properties);
  Future<void> screen(String name);
  Future<void> identify(String userId);
  Future<void> reset();
  Future<void> captureException(
    Object error,
    StackTrace? stackTrace,
    Map<String, Object> properties,
  );
  Future<void> flush();
}

/// [Analytics] over an [AnalyticsBackend], gated by [enabled]:
///
/// * nothing reaches the backend before the first `setEnabled(true)` (the
///   SDK is not even set up);
/// * while disabled, events, screens and exceptions are dropped and
///   [identify] is only remembered;
/// * enabling opts in, registers the super properties and identifies the
///   remembered user; disabling opts out.
///
/// Backend calls run one after another, in call order, and errors are
/// logged, never thrown into the app.
class SdkAnalytics implements Analytics {
  final AnalyticsBackend _backend;

  /// Sent with every event (app version, platform).
  final Map<String, Object> superProperties;

  SdkAnalytics(this._backend, {this.superProperties = const {}});

  bool _enabled = false;
  bool _setUp = false;
  String? _userId;
  String? _identified;
  Future<void> _queue = Future.value();

  @override
  bool get enabled => _enabled;

  @override
  Future<void> setEnabled(bool enabled) {
    if (enabled == _enabled) return _queue;
    _enabled = enabled;
    if (enabled) {
      final user = _userId;
      _identified = user;
      return _run(() async {
        if (!_setUp) {
          await _backend.setup();
          _setUp = true;
        }
        // The SDK persists an opt-out across launches: opt in explicitly.
        await _backend.optIn();
        await _registerSuperProperties();
        if (user != null) await _backend.identify(user);
      });
    }
    _identified = null;
    return _run(() async {
      if (_setUp) await _backend.optOut();
    });
  }

  @override
  void capture(String event, [Map<String, Object> properties = const {}]) {
    if (!_enabled) return;
    final props = Map<String, Object>.of(properties);
    _run(() => _backend.capture(event, props));
  }

  @override
  void screen(String name) {
    if (!_enabled) return;
    _run(() => _backend.screen(name));
  }

  @override
  void identify(String userId) {
    _userId = userId;
    if (!_enabled || _identified == userId) return;
    _identified = userId;
    _run(() => _backend.identify(userId));
  }

  @override
  void reset() {
    _userId = null;
    _identified = null;
    final wasSetUp = _setUp || _enabled;
    if (!wasSetUp) return;
    final enabled = _enabled;
    _run(() async {
      if (!_setUp) return;
      await _backend.reset();
      // reset() also clears the super properties.
      if (enabled) await _registerSuperProperties();
    });
  }

  @override
  void captureException(
    Object error,
    StackTrace? stackTrace, {
    bool fatal = false,
  }) {
    if (!_enabled) return;
    _run(
      () => _backend.captureException(error, stackTrace, {
        'fatal': fatal ? 'yes' : 'no',
      }),
    );
  }

  @override
  Future<void> flush() => _run(() async {
    if (_setUp && _enabled) await _backend.flush();
  });

  Future<void> _registerSuperProperties() async {
    for (final e in superProperties.entries) {
      await _backend.register(e.key, e.value);
    }
  }

  Future<void> _run(Future<void> Function() action) =>
      _queue = _queue.then((_) => action()).catchError((Object e) {
        debugPrint('Analytics: $e');
      });
}
