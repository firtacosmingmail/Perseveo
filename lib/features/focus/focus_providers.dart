/// Riverpod providers for the focus timer (docs/FOCUS.md).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sync/string_store.dart';
import '../../domain/providers.dart';
import '../notifications/notifications_providers.dart';
import '../projects/projects_providers.dart';
import 'data/focus_local_store.dart';
import 'domain/focus_events.dart';
import 'domain/focus_phases.dart';
import 'domain/focus_service.dart';
import 'models/focus_session.dart';
import 'silence/focus_dnd.dart';
import 'silence/focus_silencer.dart';

/// Device-local focus state (work / break settings, the active session's
/// phase plan). `main.dart` overrides it with a hive-backed store; tests
/// get an in-memory one (defaults 50 / 10).
final focusLocalStoreProvider = Provider<FocusLocalStore>((ref) {
  final store = FocusLocalStore(MemoryStringStore());
  ref.onDispose(store.dispose);
  return store;
});

/// The work / break lengths, for Settings.
final focusTimerSettingsProvider =
    NotifierProvider<FocusTimerSettingsNotifier, FocusTimerSettings>(
      FocusTimerSettingsNotifier.new,
    );

class FocusTimerSettingsNotifier extends Notifier<FocusTimerSettings> {
  @override
  FocusTimerSettings build() => ref.watch(focusLocalStoreProvider).settings;

  /// Saves [next]. Used by the NEXT session; a running one keeps the
  /// lengths it started with.
  Future<void> set(FocusTimerSettings next) async {
    state = next;
    await ref.read(focusLocalStoreProvider).updateSettings(next);
  }
}

/// The single [FocusService]; use it for every focus mutation.
final focusServiceProvider = Provider<FocusService>((ref) {
  final service = FocusService(
    projects: ref.watch(projectServiceProvider),
    scheduler: ref.watch(notificationSchedulerProvider),
    local: ref.watch(focusLocalStoreProvider),
    now: ref.watch(clockProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// The running or paused session (`null` when none).
final activeFocusSessionProvider = StreamProvider<FocusSession?>(
  (ref) => ref.watch(focusServiceProvider).watchActive(),
);

/// Every focus event (local and synced).
final focusEventsProvider = StreamProvider<FocusEvent>(
  (ref) => ref.watch(focusServiceProvider).events,
);

/// What "Silence my phone during focus" can do here (Android: Do Not
/// Disturb; iOS: the Shortcuts guide; web: hidden). Overridden in tests.
final focusSilencePlatformProvider = Provider<FocusSilencePlatform>(
  (ref) => FocusSilencePlatform.current,
);

/// The Do Not Disturb platform side (a fake in tests).
final focusDndProvider = Provider<FocusDnd>(
  (ref) =>
      ref.watch(focusSilencePlatformProvider) ==
          FocusSilencePlatform.unsupported
      ? const NoopFocusDnd()
      : MethodChannelFocusDnd(),
);

/// Whether the app may change Do Not Disturb (Android). Invalidate it when
/// the app comes back from the system screen.
final focusDndAccessProvider = FutureProvider<bool?>(
  (ref) => ref.watch(focusDndProvider).hasAccess(),
);

/// "Silence my phone during focus": off by default, stored on this device
/// ([FocusLocalStore.silencePhone]), never synced.
final focusSilenceProvider = NotifierProvider<FocusSilenceNotifier, bool>(
  FocusSilenceNotifier.new,
);

class FocusSilenceNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(focusLocalStoreProvider).silencePhone;

  /// Saves [value] and brings Do Not Disturb in line at once (turning it
  /// off when the setting goes off mid-session).
  Future<void> set(bool value) async {
    state = value;
    await ref.read(focusLocalStoreProvider).setSilencePhone(value);
    await ref.read(focusSilencerProvider)?.sync();
  }
}

/// Keeps Do Not Disturb in step with the focus events (Android only; `null`
/// elsewhere). Started by `NotificationsBootstrap` with the focus service.
final focusSilencerProvider = Provider<FocusSilencer?>((ref) {
  if (ref.watch(focusSilencePlatformProvider) != FocusSilencePlatform.android) {
    return null;
  }
  final silencer = FocusSilencer(
    service: ref.watch(focusServiceProvider),
    dnd: ref.watch(focusDndProvider),
    enabled: () => ref.read(focusLocalStoreProvider).silencePhone,
    now: ref.watch(clockProvider),
  );
  ref.onDispose(silencer.dispose);
  return silencer;
});
