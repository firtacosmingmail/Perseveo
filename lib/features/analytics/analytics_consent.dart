import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics_providers.dart';
import '../../data/sync/string_store.dart';

/// The user's own analytics answer (the consent prompt or the Settings
/// switch). No answer yet = `null`.
enum AnalyticsChoice { granted, denied }

/// What the ad consent (Google UMP) found out about the user's region.
enum ConsentRegion {
  /// UMP has not finished yet (the consent form may still be open).
  pending,

  /// Consent is required (EEA/UK GDPR and similar laws, or UMP could not
  /// tell): analytics stays off until the user agrees.
  required,

  /// Consent is not required here: analytics is on by default.
  notRequired,

  /// No UMP ran (web, ads off for the account, ads disabled in the build):
  /// the region is unknown, so the user is asked, like in the EEA.
  unknown,
}

/// Where the choice is kept: on this device only (hive in the app, memory in
/// tests). Never synced: it is about this install.
class AnalyticsConsentStore {
  static const boxName = 'analytics_consent';
  static const _choiceKey = 'choice';

  final StringStore _store;

  AnalyticsConsentStore(this._store);

  AnalyticsChoice? get choice => switch (_store.get(_choiceKey)) {
    'granted' => AnalyticsChoice.granted,
    'denied' => AnalyticsChoice.denied,
    _ => null,
  };

  Future<void> setChoice(AnalyticsChoice choice) =>
      _store.put(_choiceKey, choice.name);
}

/// The consent store. `main.dart` overrides it with a hive-backed one; tests
/// get an in-memory one (no answer yet).
final analyticsConsentStoreProvider = Provider<AnalyticsConsentStore>(
  (ref) => AnalyticsConsentStore(MemoryStringStore()),
);

@immutable
class AnalyticsConsentState {
  final AnalyticsChoice? choice;
  final ConsentRegion region;

  const AnalyticsConsentState({
    this.choice,
    this.region = ConsentRegion.pending,
  });

  /// Whether events may be sent: the user said yes, or never answered and
  /// lives where consent is not required. A "no" always wins.
  bool get enabled =>
      choice == AnalyticsChoice.granted ||
      (choice == null && region == ConsentRegion.notRequired);

  /// Whether to show the one-time consent prompt: no answer yet, and the
  /// region needs consent (or is unknown).
  bool get needsPrompt =>
      choice == null &&
      (region == ConsentRegion.required || region == ConsentRegion.unknown);

  AnalyticsConsentState copyWith({
    AnalyticsChoice? choice,
    ConsentRegion? region,
  }) => AnalyticsConsentState(
    choice: choice ?? this.choice,
    region: region ?? this.region,
  );
}

/// Decides whether analytics may send (docs/ANALYTICS.md "Consent") and
/// keeps the analytics service in step:
///
/// * EEA/UK (UMP: consent required) and unknown regions: OFF until the user
///   says yes in the prompt shown once after the UMP form, or turns the
///   Settings switch on;
/// * elsewhere: ON by default;
/// * the Settings switch ("Share anonymous usage analytics") overrides both
///   and is remembered on the device. Off = opted out: no events, no
///   identify.
class AnalyticsConsentController extends Notifier<AnalyticsConsentState> {
  @override
  AnalyticsConsentState build() =>
      AnalyticsConsentState(choice: ref.read(analyticsConsentStoreProvider).choice);

  /// Applies the stored answer at launch (a previous "yes" starts sending
  /// before UMP has finished).
  void start() => _apply();

  /// UMP's verdict about the region.
  void setRegion(ConsentRegion region) {
    state = state.copyWith(region: region);
    _apply();
  }

  /// The user's answer (prompt or Settings switch).
  Future<void> setAllowed(bool allowed) async {
    final choice = allowed ? AnalyticsChoice.granted : AnalyticsChoice.denied;
    state = state.copyWith(choice: choice);
    _apply();
    await ref.read(analyticsConsentStoreProvider).setChoice(choice);
  }

  void _apply() {
    if (!ref.read(analyticsAvailableProvider)) return;
    ref.read(analyticsProvider).setEnabled(state.enabled);
  }
}

final analyticsConsentProvider =
    NotifierProvider<AnalyticsConsentController, AnalyticsConsentState>(
      AnalyticsConsentController.new,
    );
