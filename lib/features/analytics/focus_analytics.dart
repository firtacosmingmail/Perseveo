import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/analytics/analytics_events.dart';
import '../../core/analytics/analytics_providers.dart';
import '../focus/domain/focus_events.dart';
import '../focus/domain/focus_service.dart';
import '../focus/focus_providers.dart';

/// Turns this device's focus timer events into focus_started,
/// focus_finished (attended yes/no, minutes) and focus_abandoned. Sessions
/// that arrive from another device (`synced`) are not counted again.
class FocusAnalytics {
  final Analytics analytics;
  late final StreamSubscription<FocusEvent> _sub;

  FocusAnalytics({required FocusService service, required this.analytics}) {
    _sub = service.events.listen(_onEvent);
  }

  void _onEvent(FocusEvent e) {
    final s = e.session;
    Duration focused() => s.focusedAt(s.endedAt ?? DateTime.now().toUtc());
    switch (e.type) {
      case FocusEventType.started:
        analytics.focusStarted(plannedMinutes: roundedMinutes(s.plannedLength));
      case FocusEventType.finished:
        analytics.focusFinished(
          attended: e.attended,
          minutes: roundedMinutes(focused()),
        );
      case FocusEventType.abandoned:
        analytics.focusAbandoned(minutes: roundedMinutes(focused()));
      default:
        break;
    }
  }

  Future<void> dispose() => _sub.cancel();
}

/// Started by `AnalyticsBootstrap`.
final focusAnalyticsProvider = Provider<FocusAnalytics>((ref) {
  final f = FocusAnalytics(
    service: ref.watch(focusServiceProvider),
    analytics: ref.watch(analyticsProvider),
  );
  ref.onDispose(f.dispose);
  return f;
});
