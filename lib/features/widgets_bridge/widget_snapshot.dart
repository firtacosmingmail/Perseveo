import 'dart:convert';

import '../../core/utils/dates.dart';
import '../../data/models/completion_log.dart';
import '../../data/models/habit.dart';
import '../../data/models/quote.dart';
import '../../domain/recurrence.dart';
import '../projects/domain/goal_progress.dart';
import '../projects/models/projects_data.dart';
import '../projects/ui/widgets/project_widgets.dart' show projectColor;
import 'widget_constants.dart';
import 'widget_focus.dart';

export 'widget_focus.dart';

/// What the home-screen widgets show (schema: `docs/WIDGETS.md`).
enum WidgetSnapshotState {
  ok(WidgetConstants.stateOk),
  signedOut(WidgetConstants.stateSignedOut),
  noHabits(WidgetConstants.stateNoHabits);

  final String wire;

  const WidgetSnapshotState(this.wire);

  static WidgetSnapshotState fromWire(String? value) => values.firstWhere(
    (s) => s.wire == value,
    orElse: () => WidgetSnapshotState.signedOut,
  );
}

/// One due habit as the widgets see it.
class WidgetHabit {
  final String id;
  final String name;
  final String emoji;

  /// ARGB (`0xAARRGGBB`, unsigned: read it as a 64-bit integer natively).
  final int color;
  final bool done;

  const WidgetHabit({
    required this.id,
    required this.name,
    required this.emoji,
    required this.color,
    required this.done,
  });

  /// `#RRGGBB` (habit colours are opaque).
  String get colorHex =>
      '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  WidgetHabit copyWith({bool? done}) => WidgetHabit(
    id: id,
    name: name,
    emoji: emoji,
    color: color,
    done: done ?? this.done,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'emoji': emoji,
    'color': color,
    'colorHex': colorHex,
    'done': done,
    'toggleUri': WidgetConstants.toggleUri(id),
  };

  factory WidgetHabit.fromJson(Map<String, dynamic> json) => WidgetHabit(
    id: json['id'] as String,
    name: json['name'] as String,
    emoji: json['emoji'] as String,
    color: (json['color'] as num).toInt(),
    done: json['done'] as bool? ?? false,
  );

  @override
  bool operator ==(Object other) =>
      other is WidgetHabit &&
      other.id == id &&
      other.name == name &&
      other.emoji == emoji &&
      other.color == color &&
      other.done == done;

  @override
  int get hashCode => Object.hash(id, name, emoji, color, done);
}

/// Today's quote as the widgets see it.
class WidgetQuote {
  final String text;

  /// `null` for anonymous quotes.
  final String? author;

  /// The local day (`yyyy-MM-dd`) this is the quote of, or `null` when
  /// unknown (snapshots written before 2026-10-23). The background refresh
  /// fetches a new quote when it is not today.
  final String? day;

  const WidgetQuote({required this.text, this.author, this.day});

  factory WidgetQuote.fromQuote(Quote quote, {DateTime? day}) => WidgetQuote(
    text: quote.text,
    author: quote.author,
    day: day == null ? null : dateKey(day),
  );

  /// "— Author" or "— Unknown" (same as `Quote.attribution`).
  String get attribution => '— ${author ?? 'Unknown'}';

  Map<String, dynamic> toJson() => {
    'text': text,
    'author': author,
    'attribution': attribution,
    'day': day,
  };

  factory WidgetQuote.fromJson(Map<String, dynamic> json) => WidgetQuote(
    text: json['text'] as String,
    author: json['author'] as String?,
    day: json['day'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is WidgetQuote &&
      other.text == text &&
      other.author == author &&
      other.day == day;

  @override
  int get hashCode => Object.hash(text, author, day);
}

/// The habits due on a coming day, precomputed by the app from local data
/// so that the snapshot can roll over at midnight without the app (see
/// [WidgetSnapshot.rolledOverTo]).
class WidgetUpcomingDay {
  /// `yyyy-MM-dd` (local day).
  final String date;

  /// Due habits of [date], in app order, all not done.
  final List<WidgetHabit> habits;

  const WidgetUpcomingDay({required this.date, required this.habits});

  Map<String, dynamic> toJson() => {
    'date': date,
    'habits': [for (final h in habits) h.toJson()],
  };

  factory WidgetUpcomingDay.fromJson(Map<String, dynamic> json) =>
      WidgetUpcomingDay(
        date: json['date'] as String,
        habits: [
          for (final h in (json['habits'] as List? ?? const []))
            WidgetHabit.fromJson(Map<String, dynamic>.from(h as Map)),
        ],
      );
}

/// Snapshot v4: the days left to one active goal's date (the Focus widget's
/// countdown line). Natives recompute the days from [deadline] and the
/// device's local date, so the line rolls over at midnight without the app
/// (docs/WIDGETS.md "Countdown").
class WidgetCountdown {
  final String goalId;
  final String projectId;

  /// The goal title, cut to [WidgetFocus.maxTextLength].
  final String title;

  /// The project name, cut the same way.
  final String project;

  /// ARGB (`0xAARRGGBB`), the app's project colour.
  final int color;

  /// `yyyy-MM-dd` (local day).
  final String deadline;

  /// Days left at the write time (`daysLeftUntil`), for readers that do not
  /// recompute.
  final int daysLeft;

  const WidgetCountdown({
    required this.goalId,
    required this.projectId,
    required this.title,
    required this.project,
    required this.color,
    required this.deadline,
    required this.daysLeft,
  });

  /// "37 days left" / "1 day left" / "Due today" at the write time.
  String get text => countdownForDays(daysLeft);

  /// Tap target: the goal's screen.
  String get uri => WidgetConstants.goalUri(projectId, goalId);

  Map<String, dynamic> toJson() => {
    'goalId': goalId,
    'projectId': projectId,
    'title': title,
    'project': project,
    'color': color,
    'colorHex':
        '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
    'deadline': deadline,
    'daysLeft': daysLeft,
    'text': text,
    'uri': uri,
  };

  static WidgetCountdown? fromJson(Map<String, dynamic> json) {
    final goalId = json['goalId'], deadline = json['deadline'];
    if (goalId is! String || deadline is! String) return null;
    return WidgetCountdown(
      goalId: goalId,
      projectId: json['projectId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      project: json['project'] as String? ?? '',
      color: (json['color'] as num?)?.toInt() ?? 0xFF7C4DFF,
      deadline: deadline,
      daysLeft: (json['daysLeft'] as num?)?.toInt() ?? 0,
    );
  }

  /// At most this many countdowns are written (soonest deadline first).
  static const maxCount = 3;
}

/// The `countdowns` of the snapshot: [countdownGoals] (active goals, not
/// done, non-archived project, deadline today or later, soonest first), at
/// most [WidgetCountdown.maxCount]. Empty without data.
List<WidgetCountdown> buildWidgetCountdowns(
  ProjectsData? data,
  DateTime today,
) {
  if (data == null) return const [];
  String cut(String s) {
    final t = s.trim();
    if (t.length <= WidgetFocus.maxTextLength) return t;
    return '${t.substring(0, WidgetFocus.maxTextLength - 1)}…';
  }

  return [
    for (final g in countdownGoals(data, today).take(WidgetCountdown.maxCount))
      WidgetCountdown(
        goalId: g.id,
        projectId: g.projectId,
        title: cut(g.title),
        project: cut(data.project(g.projectId)?.name ?? ''),
        color: projectColor(
          g.projectId,
          data.project(g.projectId)?.colorValue,
        ).toARGB32(),
        deadline: dateKey(g.deadline),
        daysLeft: daysLeftUntil(g.deadline, today)!,
      ),
  ];
}

/// The Plus gate of the home-screen widgets (docs/WIDGETS.md "Plus gate",
/// docs/PLUS.md): locked only when this build can sell Plus ([plusOffered]:
/// the paywall flag on AND purchases available) AND the account is not on
/// Plus (trial included). Signed out counts as not on Plus. With the flag
/// off, no RevenueCat key, or on web, nobody is locked.
bool widgetsLockedFor({required bool plusOffered, required bool plus}) =>
    plusOffered && !plus;

/// The whole widget payload, stored as one JSON string under
/// [WidgetConstants.snapshotKey].
class WidgetSnapshot {
  final int version;

  /// Local calendar day (`yyyy-MM-dd`) the habits and done flags are for.
  final String date;

  /// When the snapshot was written (UTC).
  final DateTime generatedAt;
  final WidgetSnapshotState state;

  /// Today's due habits (empty unless [state] is `ok`), in app order.
  final List<WidgetHabit> habits;
  final WidgetQuote? quote;

  /// The due habits of the next [upcomingDayCount] days (after [date]),
  /// oldest first; empty when signed out.
  final List<WidgetUpcomingDay> upcoming;

  /// The Focus widget's data (`null` when signed out, or in a snapshot
  /// written by an app before schema version 2).
  final WidgetFocus? focus;

  /// v4: the days left to the active goals' dates (at most
  /// [WidgetCountdown.maxCount], soonest first); empty when signed out and
  /// in older snapshots.
  final List<WidgetCountdown> countdowns;

  /// v5: the account is on Plus (trial included); `null` in older
  /// snapshots. Informational: the widgets read [widgetsLocked] only.
  final bool? plus;

  /// v5: this build can sell Plus (paywall flag on and purchases
  /// available); `null` in older snapshots. Kept so the background refresh
  /// can apply the gate to a signed-out snapshot without the app.
  final bool? plusOffered;

  /// v5: the widgets show their locked preview ([widgetsLockedFor]).
  /// `null` (an older snapshot) means NOT locked.
  final bool? widgetsLocked;

  /// Whether the widgets are locked; a missing field is not locked.
  bool get isLocked => widgetsLocked ?? false;

  const WidgetSnapshot({
    this.version = WidgetConstants.snapshotSchemaVersion,
    required this.date,
    required this.generatedAt,
    required this.state,
    this.habits = const [],
    this.quote,
    this.upcoming = const [],
    this.focus,
    this.countdowns = const [],
    this.plus,
    this.plusOffered,
    this.widgetsLocked,
  });

  /// How many coming days the app precomputes (covers a phone left alone
  /// for a week, e.g. in Doze, with the app never opened).
  static const upcomingDayCount = 7;

  int get doneCount => habits.where((h) => h.done).length;

  WidgetSnapshot copyWith({
    String? date,
    DateTime? generatedAt,
    WidgetSnapshotState? state,
    List<WidgetHabit>? habits,
    WidgetQuote? quote,
    bool clearQuote = false,
    List<WidgetUpcomingDay>? upcoming,
    WidgetFocus? focus,
    bool clearFocus = false,
    List<WidgetCountdown>? countdowns,
    bool? plus,
    bool? plusOffered,
    bool? widgetsLocked,
  }) => WidgetSnapshot(
    version: version,
    date: date ?? this.date,
    generatedAt: generatedAt ?? this.generatedAt,
    state: state ?? this.state,
    habits: habits ?? this.habits,
    quote: clearQuote ? null : (quote ?? this.quote),
    upcoming: upcoming ?? this.upcoming,
    focus: clearFocus ? null : (focus ?? this.focus),
    countdowns: countdowns ?? this.countdowns,
    plus: plus ?? this.plus,
    plusOffered: plusOffered ?? this.plusOffered,
    widgetsLocked: widgetsLocked ?? this.widgetsLocked,
  );

  /// This snapshot moved to the local day [todayKey] (`yyyy-MM-dd`) from
  /// local data only: the habits become that day's precomputed [upcoming]
  /// entry (all not done), or, past the precomputed window, the old list
  /// with every habit not done. The state follows (`ok` / `noHabits`;
  /// `signedOut` stays). The quote is kept: its `day` says whether it is
  /// still yesterday's. Returns `this` when [date] is not before [todayKey].
  WidgetSnapshot rolledOverTo(String todayKey) {
    // ISO dates compare correctly as strings.
    if (date.compareTo(todayKey) >= 0) return this;
    final later = [
      for (final u in upcoming)
        if (u.date.compareTo(todayKey) > 0) u,
    ];
    if (state == WidgetSnapshotState.signedOut) {
      return copyWith(
        date: todayKey,
        habits: const [],
        upcoming: const [],
        countdowns: const [],
      );
    }
    final entry = upcoming.where((u) => u.date == todayKey).firstOrNull;
    final habits = entry != null
        ? [for (final h in entry.habits) h.copyWith(done: false)]
        : [for (final h in this.habits) h.copyWith(done: false)];
    return copyWith(
      date: todayKey,
      state: habits.isEmpty
          ? WidgetSnapshotState.noHabits
          : WidgetSnapshotState.ok,
      habits: habits,
      upcoming: later,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'date': date,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'state': state.wire,
    'habits': [for (final h in habits) h.toJson()],
    'doneCount': doneCount,
    'totalCount': habits.length,
    'quote': quote?.toJson(),
    'upcoming': [for (final u in upcoming) u.toJson()],
    'focus': focus?.toJson(),
    'countdowns': [for (final c in countdowns) c.toJson()],
    'plus': ?plus,
    'plusOffered': ?plusOffered,
    'widgetsLocked': ?widgetsLocked,
  };

  String encode() => jsonEncode(toJson());

  factory WidgetSnapshot.fromJson(Map<String, dynamic> json) => WidgetSnapshot(
    version:
        (json['version'] as num?)?.toInt() ??
        WidgetConstants.snapshotSchemaVersion,
    date: json['date'] as String,
    generatedAt: DateTime.parse(json['generatedAt'] as String),
    state: WidgetSnapshotState.fromWire(json['state'] as String?),
    habits: [
      for (final h in (json['habits'] as List? ?? const []))
        WidgetHabit.fromJson(Map<String, dynamic>.from(h as Map)),
    ],
    quote: json['quote'] == null
        ? null
        : WidgetQuote.fromJson(Map<String, dynamic>.from(json['quote'] as Map)),
    upcoming: [
      for (final u in (json['upcoming'] as List? ?? const []))
        WidgetUpcomingDay.fromJson(Map<String, dynamic>.from(u as Map)),
    ],
    focus: json['focus'] is Map
        ? WidgetFocus.fromJson(Map<String, dynamic>.from(json['focus'] as Map))
        : null,
    countdowns: [
      for (final c in (json['countdowns'] as List? ?? const []))
        if (c is Map) ?WidgetCountdown.fromJson(Map<String, dynamic>.from(c)),
    ],
    plus: json['plus'] is bool ? json['plus'] as bool : null,
    plusOffered: json['plusOffered'] is bool
        ? json['plusOffered'] as bool
        : null,
    widgetsLocked: json['widgetsLocked'] is bool
        ? json['widgetsLocked'] as bool
        : null,
  );

  /// Parses [raw]; `null` if it is missing or unreadable.
  static WidgetSnapshot? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return WidgetSnapshot.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } on Object {
      return null;
    }
  }

  /// The same content ignoring [generatedAt] (to skip needless refreshes).
  bool sameContentAs(WidgetSnapshot other) =>
      _contentKey() == other._contentKey();

  /// Whether the Plus gate ([widgetsLocked]) is the same: when it changes,
  /// every widget is refreshed.
  bool sameGateAs(WidgetSnapshot other) => isLocked == other.isLocked;

  /// Whether everything but [focus] and [countdowns] (and [generatedAt])
  /// is the same: the habit and quote widgets need no refresh.
  bool sameContentExceptFocusAs(WidgetSnapshot other) =>
      _contentKey(withFocus: false) == other._contentKey(withFocus: false);

  /// Whether [focus] and [countdowns] (both shown by the Focus widget) are
  /// the same: the Focus widget needs no refresh.
  bool sameFocusAs(WidgetSnapshot other) =>
      jsonEncode([focus?.toJson(), toJson()['countdowns']]) ==
      jsonEncode([other.focus?.toJson(), other.toJson()['countdowns']]);

  String _contentKey({bool withFocus = true}) {
    final json = toJson()..remove('generatedAt');
    if (!withFocus) {
      json
        ..remove('focus')
        ..remove('countdowns');
    }
    return jsonEncode(json);
  }
}

/// Pure snapshot builder.
///
/// * [signedIn] false → `signedOut` (no habits; the quote is kept if given).
/// * [dueToday] empty → `noHabits`.
/// * Otherwise `ok`, with `done` read from [log] for [today].
///
/// [quoteDay] is the day [quote] belongs to. When signed in and
/// [allHabits] is given, the due habits of the next
/// [WidgetSnapshot.upcomingDayCount] days are precomputed from it and [log]
/// (`upcoming`), so the snapshot can roll over without the app. [focus]
/// (see `buildWidgetFocus`) and [countdowns] (see [buildWidgetCountdowns])
/// are only written when signed in. [plus] (the account is on Plus, trial
/// included) and [plusOffered] (this build can sell Plus) give the v5 plan
/// fields and the gate `widgetsLocked` ([widgetsLockedFor]).
WidgetSnapshot buildWidgetSnapshot({
  required bool signedIn,
  required DateTime today,
  required List<Habit> dueToday,
  required CompletionLog log,
  Quote? quote,
  DateTime? quoteDay,
  Iterable<Habit>? allHabits,
  WidgetFocus? focus,
  List<WidgetCountdown> countdowns = const [],
  bool plus = false,
  bool plusOffered = false,
  required DateTime now,
}) {
  final day = dateOnly(today);
  // Signed out counts as not on Plus.
  final onPlus = signedIn && plus;
  final locked = widgetsLockedFor(plusOffered: plusOffered, plus: onPlus);
  final widgetQuote = quote == null
      ? null
      : WidgetQuote.fromQuote(quote, day: quoteDay);
  if (!signedIn) {
    return WidgetSnapshot(
      date: dateKey(day),
      generatedAt: now.toUtc(),
      state: WidgetSnapshotState.signedOut,
      quote: widgetQuote,
      plus: false,
      plusOffered: plusOffered,
      widgetsLocked: locked,
    );
  }
  List<WidgetHabit> widgetHabits(Iterable<Habit> due, DateTime on) => [
    for (final h in due)
      if (!h.archived && !h.isDeleted)
        WidgetHabit(
          id: h.id,
          name: h.name,
          emoji: h.emoji,
          color: h.colorValue,
          done: log.isCompleted(h.id, on),
        ),
  ];
  final habits = widgetHabits(dueToday, day);
  final all = allHabits;
  return WidgetSnapshot(
    date: dateKey(day),
    generatedAt: now.toUtc(),
    state: habits.isEmpty
        ? WidgetSnapshotState.noHabits
        : WidgetSnapshotState.ok,
    habits: habits,
    quote: widgetQuote,
    focus: focus,
    countdowns: countdowns,
    plus: onPlus,
    plusOffered: plusOffered,
    widgetsLocked: locked,
    upcoming: all == null
        ? const []
        : [
            for (var i = 1; i <= WidgetSnapshot.upcomingDayCount; i++)
              WidgetUpcomingDay(
                date: dateKey(addDays(day, i)),
                habits: widgetHabits(
                  dueHabitsOn(all, addDays(day, i), log),
                  addDays(day, i),
                ),
              ),
          ],
  );
}
