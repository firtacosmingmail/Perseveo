import '../../../core/utils/dates.dart';
import '../../projects/models/clock_time.dart';
import '../domain/onboarding_options.dart';

/// Why the chosen start/end cannot be booked (step 5).
enum TimeProblem {
  /// The end the user picked is at or before the start (e.g. 23:00–00:30:
  /// blocks never cross midnight).
  endNotAfterStart,

  /// A preset length from the start runs past 23:59.
  pastMidnight,
}

/// The onboarding wizard's answers so far. Device-local (never synced):
/// it is saved after every change, so leaving the app mid-wizard loses
/// nothing, and deleted once the plan is written.
class OnboardingDraft {
  /// Index of the step shown (0 … [lastStep]).
  final int step;

  /// Step 1.
  final String? goalType;
  final String goalTitle;

  /// Step 1 (optional): the project's name; blank = the goal title.
  final String projectName;

  /// Step 1: the project colour the user picked (ARGB); `null` = the
  /// default, the next unused palette colour (`ProjectPalette.nextDefault`).
  final int? projectColor;

  /// Step 2 (date-only).
  final DateTime? deadline;

  /// Step 3: option ids and the optional free text.
  final List<String> obstacles;
  final String obstacleNote;

  /// Step 4: option ids.
  final List<String> helps;

  /// Step 5: ISO weekdays, the part of the day and the length (`null` =
  /// [defaultSessionMinutes] of the helps).
  final Set<int> weekdays;
  final PartOfDay? partOfDay;
  final int? minutes;

  /// Step 5: the start time the user set (`null` = the part of the day's
  /// preset, [PartOfDay.preferred]).
  final ClockTime? startTime;

  /// Step 5: the end time the user set with the picker (`null` = the
  /// start plus [sessionMinutes]; the length chips are presets that clear
  /// it).
  final ClockTime? endTime;

  /// Step 6: the editable tasks (`null` = not proposed yet). They start
  /// empty; the goal type's starter tasks are shown as hints.
  final List<String>? tasks;

  /// The goal type [tasks] were proposed for.
  final String? tasksGoalType;

  /// The user changed [tasks] (then a new goal type does not replace them).
  final bool tasksEdited;

  static const lastStep = 6;
  static const defaultWeekdays = {1, 3, 5};

  const OnboardingDraft({
    this.step = 0,
    this.goalType,
    this.goalTitle = '',
    this.projectName = '',
    this.projectColor,
    this.deadline,
    this.obstacles = const [],
    this.obstacleNote = '',
    this.helps = const [],
    this.weekdays = defaultWeekdays,
    this.partOfDay,
    this.minutes,
    this.startTime,
    this.endTime,
    this.tasks,
    this.tasksGoalType,
    this.tasksEdited = false,
  });

  static const empty = OnboardingDraft();

  /// The session length in use.
  int get sessionMinutes => minutes ?? defaultSessionMinutes(helps);

  /// The start time in use: the one the user set, else the preset of the
  /// part of the day (`null` when neither is chosen yet).
  ClockTime? get effectiveStart => startTime ?? partOfDay?.preferred;

  /// The end time in use, in minutes of the day (may be ≥ 24 h or ≤ the
  /// start: then [timeProblem] says why it cannot be booked): the one the
  /// user set, else the start plus [sessionMinutes]. `null` without a
  /// start.
  int? get _endMinutes {
    final s = effectiveStart;
    if (s == null) return null;
    return endTime?.minutesOfDay ?? s.minutesOfDay + sessionMinutes;
  }

  /// What is wrong with the start/end pair, or `null` when it can be
  /// booked (or no start is chosen yet).
  ///
  /// Blocks never cross midnight (a time block has one date per session),
  /// so an end at or before the start, or a preset length that runs past
  /// 23:59, is refused with a message rather than split over two days.
  TimeProblem? get timeProblem {
    final s = effectiveStart;
    final e = _endMinutes;
    if (s == null || e == null) return null;
    if (endTime != null) {
      return e <= s.minutesOfDay ? TimeProblem.endNotAfterStart : null;
    }
    return e > lastEndMinutes ? TimeProblem.pastMidnight : null;
  }

  /// The end time to book (`null` without a start or with a
  /// [timeProblem]).
  ClockTime? get effectiveEnd {
    final e = _endMinutes;
    if (e == null || timeProblem != null) return null;
    return ClockTime(e ~/ 60, e % 60);
  }

  /// The length in minutes of [effectiveStart]–[effectiveEnd] (`null`
  /// when it cannot be booked). The length chip with this value shows as
  /// selected.
  int? get effectiveMinutes {
    final s = effectiveStart, e = effectiveEnd;
    if (s == null || e == null) return null;
    return e.minutesOfDay - s.minutesOfDay;
  }

  /// The latest end of a block: 23:59 (blocks never cross midnight).
  static const lastEndMinutes = 23 * 60 + 59;

  /// The project name to create.
  String get effectiveProjectName =>
      projectName.trim().isEmpty ? goalTitle.trim() : projectName.trim();

  /// Nothing answered yet.
  bool get isBlank =>
      step == 0 &&
      goalType == null &&
      goalTitle.trim().isEmpty &&
      projectName.trim().isEmpty;

  OnboardingDraft copyWith({
    int? step,
    String? Function()? goalType,
    String? goalTitle,
    String? projectName,
    int? Function()? projectColor,
    DateTime? Function()? deadline,
    List<String>? obstacles,
    String? obstacleNote,
    List<String>? helps,
    Set<int>? weekdays,
    PartOfDay? Function()? partOfDay,
    int? Function()? minutes,
    ClockTime? Function()? startTime,
    ClockTime? Function()? endTime,
    List<String>? Function()? tasks,
    String? Function()? tasksGoalType,
    bool? tasksEdited,
  }) => OnboardingDraft(
    step: step ?? this.step,
    goalType: goalType != null ? goalType() : this.goalType,
    goalTitle: goalTitle ?? this.goalTitle,
    projectName: projectName ?? this.projectName,
    projectColor: projectColor != null ? projectColor() : this.projectColor,
    deadline: deadline != null ? deadline() : this.deadline,
    obstacles: obstacles ?? this.obstacles,
    obstacleNote: obstacleNote ?? this.obstacleNote,
    helps: helps ?? this.helps,
    weekdays: weekdays ?? this.weekdays,
    partOfDay: partOfDay != null ? partOfDay() : this.partOfDay,
    minutes: minutes != null ? minutes() : this.minutes,
    startTime: startTime != null ? startTime() : this.startTime,
    endTime: endTime != null ? endTime() : this.endTime,
    tasks: tasks != null ? tasks() : this.tasks,
    tasksGoalType: tasksGoalType != null ? tasksGoalType() : this.tasksGoalType,
    tasksEdited: tasksEdited ?? this.tasksEdited,
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'step': step,
    'goalType': goalType,
    'goalTitle': goalTitle,
    'projectName': projectName,
    'projectColor': projectColor,
    'deadline': deadline == null ? null : dateKey(deadline!),
    'obstacles': obstacles,
    'obstacleNote': obstacleNote,
    'helps': helps,
    'weekdays': weekdays.toList()..sort(),
    'partOfDay': partOfDay?.name,
    'minutes': minutes,
    'startTime': startTime?.toString(),
    'endTime': endTime?.toString(),
    'tasks': tasks,
    'tasksGoalType': tasksGoalType,
    'tasksEdited': tasksEdited,
  };

  /// Lenient: missing or malformed fields fall back to the defaults.
  factory OnboardingDraft.fromJson(Map<String, dynamic> j) {
    List<String> strings(Object? v) =>
        v is List ? [for (final s in v) if (s is String) s] : const [];
    DateTime? date(Object? v) {
      if (v is! String) return null;
      try {
        return parseDateKey(v);
      } on FormatException {
        return null;
      }
    }

    ClockTime? time(Object? v) {
      if (v is! String) return null;
      try {
        return ClockTime.parse(v);
      } on FormatException {
        return null;
      }
    }

    final days = j['weekdays'];
    final step = j['step'];
    return OnboardingDraft(
      step: step is int ? step.clamp(0, lastStep) : 0,
      goalType: j['goalType'] as String?,
      goalTitle: j['goalTitle'] as String? ?? '',
      projectName: j['projectName'] as String? ?? '',
      projectColor: j['projectColor'] is int ? j['projectColor'] as int : null,
      deadline: date(j['deadline']),
      obstacles: strings(j['obstacles']),
      obstacleNote: j['obstacleNote'] as String? ?? '',
      helps: strings(j['helps']),
      weekdays: days is List
          ? {for (final d in days) if (d is int && d >= 1 && d <= 7) d}
          : defaultWeekdays,
      partOfDay: PartOfDay.fromName(j['partOfDay'] as String?),
      minutes: j['minutes'] as int?,
      startTime: time(j['startTime']),
      endTime: time(j['endTime']),
      tasks: j['tasks'] is List ? strings(j['tasks']) : null,
      tasksGoalType: j['tasksGoalType'] as String?,
      tasksEdited: j['tasksEdited'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is OnboardingDraft &&
      _json(other) == _json(this);

  static String _json(OnboardingDraft d) => d.toJson().toString();

  @override
  int get hashCode => _json(this).hashCode;
}
