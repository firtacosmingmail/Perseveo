import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/feature_flags.dart';
import '../../core/router/app_router.dart';
import '../auth/auth_providers.dart';
import '../focus/focus_providers.dart';
import '../projects/notifications/project_notifications_providers.dart';
import 'inbox/notification_inbox_providers.dart';
import 'notification_taps.dart';
import 'notifications_providers.dart';
import 'reminder_check/reminder_check_providers.dart';

/// Starts reminder syncing once the app is up and resyncs on resume (which
/// also tops up every-N-days one-shot reminders). Also runs the Projects
/// notifications: started after the habit reminders (same scheduler),
/// re-planned on resume (the rolling window) and on sign-in / sign-out.
/// With `FeatureFlags.focusTimer`, also starts the `FocusService` and routes
/// notification taps (`notificationTapLocation`, the one place that reads
/// payloads: "Start focus", a session start, the lead reminder, "Block
/// done"). Wraps the app in
/// `main.dart`; tests that pump `HabitQuestApp` directly skip it.
class NotificationsBootstrap extends ConsumerStatefulWidget {
  final Widget child;

  const NotificationsBootstrap({super.key, required this.child});

  @override
  ConsumerState<NotificationsBootstrap> createState() =>
      _NotificationsBootstrapState();
}

class _NotificationsBootstrapState
    extends ConsumerState<NotificationsBootstrap> {
  AppLifecycleListener? _lifecycle;
  NotificationTapHub? _taps;

  @override
  void initState() {
    super.initState();
    final controller = ref.read(notificationsControllerProvider);
    final projects = ref.read(projectNotificationsControllerProvider);
    // The focus timer (behind its flag): finishes a session that ran out
    // while the app was closed and keeps its "Block done" notification.
    final focus = ref.read(featureFlagsProvider).focusTimer
        ? ref.read(focusServiceProvider)
        : null;
    final focusTimer = ref.read(featureFlagsProvider).focusTimer;
    // "Silence my phone during focus" (Android): follows the focus events;
    // its first sync turns Do Not Disturb off when no session is running.
    final silencer = focusTimer ? ref.read(focusSilencerProvider) : null;
    if (focusTimer) {
      // Set before the scheduler's init, which reports the launching tap.
      final taps = ref.read(notificationTapsProvider);
      _taps = taps;
      taps.listen((tap) {
        final location = notificationTapLocation(tap, focusTimer: true);
        if (location != null) ref.read(routerProvider).go(location);
      });
    }
    final reminderCheck = ref.read(reminderCheckProvider.notifier);
    // Missed notifications (docs/NOTIFICATIONS.md): what fired while the app
    // was away goes into the notifications list, and at most one is offered
    // as a banner. Runs BEFORE every re-plan, which would otherwise drop
    // those from the ledger unseen.
    final inbox = ref.read(notificationInboxProvider);
    // Sequential: the scheduler's one-time init runs in the first start.
    // The week-2 reminder re-check runs before the Projects controller
    // re-plans, so it sees what the system still had waiting.
    final owner = _ownerOf(ref.read(authControllerProvider));
    (owner == null ? Future<void>.value() : inbox.bindOwner(owner))
        .then((_) => inbox.reconcile())
        .then((_) => controller.start())
        .then((_) => reminderCheck.runIfDue())
        .then((_) => projects.start())
        .then((_) => focus?.init())
        .then((_) => silencer?.start());
    _lifecycle = AppLifecycleListener(
      onResume: () {
        inbox.reconcile().whenComplete(() {
          controller.resync();
          projects.resync();
          focus?.refresh();
          silencer?.sync();
          // Back from the system settings: a fixed problem hides the
          // warning.
          reminderCheck.runIfDue(checkPending: false);
        });
      },
      // What fired while the app was open was seen: listed, never offered
      // again as a banner.
      onPause: () => inbox.reconcile(offerBanner: false),
    );
    ref.listenManual<bool>(
      authControllerProvider.select((s) => s is SignedIn),
      (previous, next) {
        if (previous != null && previous != next) projects.resync();
      },
    );
    // The list is per account: a sign-out or another account drops it.
    ref.listenManual<String?>(authControllerProvider.select(_ownerOf), (
      previous,
      next,
    ) {
      if (next != null && previous != next) inbox.bindOwner(next);
    });
  }

  /// The account id, `''` signed out, `null` while the session is still
  /// being restored (nothing is dropped then).
  static String? _ownerOf(AuthState s) => switch (s) {
    SignedIn(:final session) => session.user.id,
    SignedOut() => '',
    AuthUnknown() => null,
  };

  @override
  void dispose() {
    _lifecycle?.dispose();
    _taps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
