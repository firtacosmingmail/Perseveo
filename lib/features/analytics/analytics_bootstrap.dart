import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics_providers.dart';
import '../../core/router/app_router.dart';
import '../ads/ad_service.dart';
import 'analytics_consent.dart';
import 'analytics_consent_ui.dart';
import 'focus_analytics.dart';

/// Starts analytics after the first frame (docs/ANALYTICS.md "Consent"):
///
/// 1. applies the answer stored on this device (if any);
/// 2. waits for the ad consent (UMP form, then ATT on iOS) and takes its
///    region verdict: consent required (EEA/UK) / not required / unknown
///    (no UMP: web, ads off);
/// 3. when the region needs consent and the user never answered, shows the
///    analytics prompt once, right after the UMP form.
///
/// Also starts the focus timer events listener. Does nothing in builds
/// without a PostHog key. Wraps the app in `main.dart` inside
/// `AdsBootstrap`.
class AnalyticsBootstrap extends ConsumerStatefulWidget {
  final Widget child;

  const AnalyticsBootstrap({super.key, required this.child});

  @override
  ConsumerState<AnalyticsBootstrap> createState() => _AnalyticsBootstrapState();
}

class _AnalyticsBootstrapState extends ConsumerState<AnalyticsBootstrap> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_start());
    });
  }

  Future<void> _start() async {
    if (!ref.read(analyticsAvailableProvider)) return;
    ref.read(focusAnalyticsProvider);
    final consent = ref.read(analyticsConsentProvider.notifier);
    consent.start();

    final ads = ref.read(adServiceProvider);
    bool? required;
    if (ref.read(adsVisibleProvider) && ads.managesConsent) {
      required = await ads.consentRequired();
    }
    if (!mounted) return;
    consent.setRegion(switch (required) {
      true => ConsentRegion.required,
      false => ConsentRegion.notRequired,
      null => ConsentRegion.unknown,
    });
    if (!ref.read(analyticsConsentProvider).needsPrompt) return;

    final dialogContext = await _navigatorContext();
    if (dialogContext == null || !dialogContext.mounted) return;
    final allowed = await showAnalyticsConsentDialog(dialogContext);
    if (allowed != null && mounted) await consent.setAllowed(allowed);
  }

  /// A context under the app's navigator: this widget's own when it sits
  /// below one (tests), otherwise the router's (in the app it wraps
  /// MaterialApp). Waits a few frames for the first route to be built.
  Future<BuildContext?> _navigatorContext() async {
    for (var i = 0; i < 20; i++) {
      if (!mounted) return null;
      if (Navigator.maybeOf(context) != null) return context;
      final routed = ref
          .read(routerProvider)
          .routerDelegate
          .navigatorKey
          .currentContext;
      if (routed != null) return routed;
      await WidgetsBinding.instance.endOfFrame;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
