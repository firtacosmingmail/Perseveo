/// The week-2 reminder re-check (docs/NOTIFICATIONS.md "Reminder check"):
/// pure rules, no platform calls. [ReminderCheckService] gathers a
/// [ReminderHealthSnapshot] and feeds it through [findReminderIssues] and
/// [RecheckState.afterCheck].
library;

/// Something that can stop reminders from arriving.
enum ReminderIssue {
  /// Notifications are off for Perseveo (permission denied or turned off).
  notificationsOff,

  /// Reminders that should be waiting in the system are gone (Android:
  /// the app was force-stopped or put to deep sleep, which clears alarms).
  notScheduled,

  /// Android: "Alarms & reminders" is off, so reminders may come late.
  exactAlarmsOff,

  /// Android: battery optimisation is on and no reminder was seen since
  /// setup; on some phones (Samsung "Sleeping apps") it holds them back.
  batteryOptimised,
}

/// What the platform says right now. `null` means "unknown / does not apply
/// here" and never raises an issue.
class ReminderHealthSnapshot {
  final bool? notificationsEnabled;
  final bool? exactAlarmsAllowed;

  /// Android: whether the app is exempt from battery optimisation.
  final bool? ignoringBatteryOptimizations;

  /// Ids of the reminders the app plans to have waiting right now
  /// (Projects notifications), or `null` when not checked (e.g. on resume,
  /// while a re-plan may be running).
  final Set<int>? plannedIds;

  /// Ids of the notifications the system really has waiting.
  final Set<int> pendingIds;

  /// The last time a reminder was seen delivered (shown in the
  /// notification centre / tray, or tapped).
  final DateTime? lastDeliveredAt;

  const ReminderHealthSnapshot({
    this.notificationsEnabled,
    this.exactAlarmsAllowed,
    this.ignoringBatteryOptimizations,
    this.plannedIds,
    this.pendingIds = const {},
    this.lastDeliveredAt,
  });
}

/// The issues in [s], most important first. [setupAt]: when reminders
/// were set up; delivery evidence only counts after it.
List<ReminderIssue> findReminderIssues(
  ReminderHealthSnapshot s, {
  required DateTime? setupAt,
}) {
  final issues = <ReminderIssue>[];
  if (s.notificationsEnabled == false) {
    // Nothing else matters until this is fixed.
    return const [ReminderIssue.notificationsOff];
  }
  final planned = s.plannedIds;
  if (planned != null &&
      planned.isNotEmpty &&
      planned.intersection(s.pendingIds).isEmpty) {
    issues.add(ReminderIssue.notScheduled);
  }
  if (s.exactAlarmsAllowed == false) issues.add(ReminderIssue.exactAlarmsOff);
  final delivered = s.lastDeliveredAt;
  final seenSinceSetup =
      delivered != null && (setupAt == null || delivered.isAfter(setupAt));
  // Battery optimisation is Android's default for every app and harmless on
  // most phones: only an issue without any sign of a delivered reminder.
  if (s.ignoringBatteryOptimizations == false && !seenSinceSetup) {
    issues.add(ReminderIssue.batteryOptimised);
  }
  return issues;
}

/// Where the one-time re-check stands.
enum RecheckPhase {
  /// Not run yet (before day [RecheckState.firstCheckAfter]).
  waiting,

  /// Something stopped: Today shows the warning.
  warning,

  /// The warning was dismissed; checked once more
  /// [RecheckState.recheckAfterDismiss] later.
  dismissed,

  /// Finished: all fine, fixed, or the warning was shown its last time.
  done,
}

/// The re-check's saved state (device-local, [ReminderCheckStore]).
class RecheckState {
  /// The re-check runs on the first app start from this long after setup
  /// (days 10–14 for anyone who opens the app at least every few days).
  static const firstCheckAfter = Duration(days: 10);

  /// A dismissed warning is checked again this long later and shown once
  /// more only if still broken.
  static const recheckAfterDismiss = Duration(days: 3);

  /// The warning is shown at most this many times.
  static const maxShows = 2;

  final RecheckPhase phase;

  /// When reminders were set up (wizard finished, or the first test from
  /// Settings); `null`: never, so no re-check.
  final DateTime? setupAt;
  final DateTime? dismissedAt;

  /// How many times the warning was raised.
  final int shows;

  /// The issues behind the current warning.
  final List<ReminderIssue> issues;

  const RecheckState({
    this.phase = RecheckPhase.waiting,
    this.setupAt,
    this.dismissedAt,
    this.shows = 0,
    this.issues = const [],
  });

  static const initial = RecheckState();

  bool get showWarning => phase == RecheckPhase.warning;

  /// Whether a check should run at [now]. While the warning is up it runs
  /// on every start / resume, so a fix in the system settings hides it.
  bool isDue(DateTime now) => switch (phase) {
    RecheckPhase.waiting =>
      setupAt != null && !now.isBefore(setupAt!.add(firstCheckAfter)),
    RecheckPhase.warning => true,
    RecheckPhase.dismissed =>
      dismissedAt == null ||
          !now.isBefore(dismissedAt!.add(recheckAfterDismiss)),
    RecheckPhase.done => false,
  };

  /// The state after a check at [now] that found [found].
  ///
  /// [ReminderIssue.notScheduled] stays on a raised warning until it is
  /// dismissed: the app re-plans the cleared reminders right after the
  /// check, so later checks cannot see it again.
  RecheckState afterCheck(List<ReminderIssue> found, DateTime now) {
    if (phase == RecheckPhase.warning &&
        issues.contains(ReminderIssue.notScheduled) &&
        !found.contains(ReminderIssue.notScheduled)) {
      found = [
        ...found.where((i) => i == ReminderIssue.notificationsOff),
        ReminderIssue.notScheduled,
        ...found.where((i) => i != ReminderIssue.notificationsOff),
      ];
    }
    if (found.isEmpty) return _copy(phase: RecheckPhase.done, issues: const []);
    return switch (phase) {
      RecheckPhase.waiting => _copy(
        phase: RecheckPhase.warning,
        shows: 1,
        issues: found,
      ),
      RecheckPhase.warning => _copy(issues: found),
      RecheckPhase.dismissed =>
        shows >= maxShows
            ? _copy(phase: RecheckPhase.done)
            : _copy(
                phase: RecheckPhase.warning,
                shows: shows + 1,
                issues: found,
              ),
      RecheckPhase.done => this,
    };
  }

  /// The user closed the warning at [now].
  RecheckState dismiss(DateTime now) {
    if (phase != RecheckPhase.warning) return this;
    if (shows >= maxShows) return _copy(phase: RecheckPhase.done);
    return _copy(phase: RecheckPhase.dismissed, dismissedAt: now);
  }

  /// Reminders were set up at [at] (kept if already set).
  RecheckState withSetup(DateTime at) =>
      setupAt != null ? this : _copy(setupAt: at);

  RecheckState _copy({
    RecheckPhase? phase,
    DateTime? setupAt,
    DateTime? dismissedAt,
    int? shows,
    List<ReminderIssue>? issues,
  }) => RecheckState(
    phase: phase ?? this.phase,
    setupAt: setupAt ?? this.setupAt,
    dismissedAt: dismissedAt ?? this.dismissedAt,
    shows: shows ?? this.shows,
    issues: issues ?? this.issues,
  );

  Map<String, Object?> toJson() => {
    'phase': phase.name,
    'setupAt': setupAt?.toUtc().toIso8601String(),
    'dismissedAt': dismissedAt?.toUtc().toIso8601String(),
    'shows': shows,
    'issues': [for (final i in issues) i.name],
  };

  static RecheckState fromJson(Map<String, dynamic> json) {
    DateTime? date(Object? raw) =>
        raw is String ? DateTime.tryParse(raw)?.toLocal() : null;
    return RecheckState(
      phase: RecheckPhase.values.firstWhere(
        (p) => p.name == json['phase'],
        orElse: () => RecheckPhase.waiting,
      ),
      setupAt: date(json['setupAt']),
      dismissedAt: date(json['dismissedAt']),
      shows: (json['shows'] as num?)?.toInt() ?? 0,
      issues: [
        for (final raw in (json['issues'] as List?) ?? const [])
          for (final i in ReminderIssue.values)
            if (i.name == raw) i,
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RecheckState &&
      other.phase == phase &&
      other.setupAt == setupAt &&
      other.dismissedAt == dismissedAt &&
      other.shows == shows &&
      _sameList(other.issues, issues);

  @override
  int get hashCode =>
      Object.hash(phase, setupAt, dismissedAt, shows, Object.hashAll(issues));

  @override
  String toString() =>
      'RecheckState(${phase.name}, setup: $setupAt, shows: $shows, $issues)';
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
