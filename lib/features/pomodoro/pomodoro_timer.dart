/// The Pomodoro widget's timer as stored in the shared widget storage
/// (`WidgetConstants.pomodoroKey`, docs/WIDGETS.md "Pomodoro widget").
///
/// The state is two timestamps, never a ticking value, so it survives app
/// kills and reboots: the countdown is always `startedAt + length - now`.
library;

import 'dart:convert';

/// What the Pomodoro shows at a given moment.
enum PomodoroStatus {
  /// Nothing stored: the widget shows Start.
  idle,

  /// Counting down to [PomodoroTimer.endsAt].
  running,

  /// The length has passed: "Done" until Reset (or a new Start).
  done,
}

/// One Pomodoro started on the widget.
class PomodoroTimer {
  /// When Start was pressed (epoch milliseconds, UTC instant).
  final int startedAtMs;

  /// Its length in seconds (the widget's configured minutes × 60).
  final int lengthSeconds;

  /// `pomodoro_widget_finished` was already recorded for this timer (by the
  /// Android alarm, a native Reset / Stop, or the app), so it is sent once.
  final bool finishedRecorded;

  const PomodoroTimer({
    required this.startedAtMs,
    required this.lengthSeconds,
    this.finishedRecorded = false,
  });

  /// The shortest and longest lengths a widget may be configured with.
  static const minMinutes = 1;
  static const maxMinutes = 180;

  /// The default length and the presets of the configuration screens.
  static const defaultMinutes = 50;
  static const presetMinutes = [25, 50, 90];

  DateTime get startedAt =>
      DateTime.fromMillisecondsSinceEpoch(startedAtMs, isUtc: true);

  DateTime get endsAt => startedAt.add(Duration(seconds: lengthSeconds));

  int get minutes => (lengthSeconds / 60).round();

  PomodoroStatus statusAt(DateTime now) =>
      now.isBefore(endsAt) ? PomodoroStatus.running : PomodoroStatus.done;

  /// Time left at [now], never negative (and never more than the length,
  /// e.g. after the clock was moved back).
  Duration remainingAt(DateTime now) {
    final left = endsAt.difference(now);
    if (left.isNegative) return Duration.zero;
    final length = Duration(seconds: lengthSeconds);
    return left > length ? length : left;
  }

  PomodoroTimer copyWith({bool? finishedRecorded}) => PomodoroTimer(
    startedAtMs: startedAtMs,
    lengthSeconds: lengthSeconds,
    finishedRecorded: finishedRecorded ?? this.finishedRecorded,
  );

  Map<String, dynamic> toJson() => {
    'startedAtMs': startedAtMs,
    'lengthSeconds': lengthSeconds,
    'finishedRecorded': finishedRecorded,
  };

  String encode() => jsonEncode(toJson());

  /// Parses the stored JSON; `null` when missing or unreadable (counts as
  /// idle).
  static PomodoroTimer? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      final started = json['startedAtMs'];
      final length = json['lengthSeconds'];
      if (started is! num || length is! num || length <= 0) return null;
      return PomodoroTimer(
        startedAtMs: started.toInt(),
        lengthSeconds: length.toInt(),
        finishedRecorded: json['finishedRecorded'] == true,
      );
    } on FormatException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is PomodoroTimer &&
      other.startedAtMs == startedAtMs &&
      other.lengthSeconds == lengthSeconds &&
      other.finishedRecorded == finishedRecorded;

  @override
  int get hashCode => Object.hash(startedAtMs, lengthSeconds, finishedRecorded);
}

/// `mm:ss`, or `h:mm:ss` from an hour.
String formatPomodoro(Duration d) {
  final total = d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}
