import 'package:uuid/uuid.dart';

import '../../../core/utils/dates.dart';
import 'json.dart';

/// What a [PlanPrompt] records.
enum PlanPromptKind {
  /// The lighter-plan offer was shown for one run of sessions.
  shrink('shrink'),

  /// The two-week check-in of a goal was shown (answer in `choice`).
  checkin('checkin'),

  /// A fresh-start offer was shown at one boundary.
  fresh('fresh'),

  /// A fresh start was taken on `freshStartOn`.
  freshStart('fresh_start');

  const PlanPromptKind(this.wire);

  /// The contract value (also the first part of the prompt key).
  final String wire;

  static PlanPromptKind? fromWire(String? v) {
    for (final k in values) {
      if (k.wire == v) return k;
    }
    return null;
  }
}

/// One fact of the bad-day kit (docs/PROJECTS.md "Bad-day kit"), synced
/// like the other projects records (last-write-wins on [updatedAt],
/// tombstone [deletedAt]):
///
/// | kind | [promptKey] |
/// |---|---|
/// | shrink | `shrink\|<projectId>\|<runKey>` (= `ShrinkOfferPrompt.id`) |
/// | checkin | `checkin\|<goalId>` (= `CheckInPrompt.id`) |
/// | fresh | `fresh\|monday\|<yyyy-MM-dd>` / `fresh\|4w\|<goalId>` |
/// | freshStart | `fresh_start\|<yyyy-MM-dd>` (+ [freshStartOn]) |
///
/// The prompt kinds use the `BadDayPrompt.id` as the key. [id] is derived
/// from [promptKey] ([idFor], UUID v5), so two devices that record the same
/// fact write the SAME record and merging devices is a union: a prompt
/// seen on either device counts as seen, and the active fresh start is the
/// latest [freshStartOn] of the live records.
class PlanPrompt {
  /// Max length of [promptKey] (also enforced by the server).
  static const maxKeyLength = 200;

  final String id;
  final String promptKey;
  final PlanPromptKind kind;

  /// The project of a shrink offer, if known.
  final String? projectId;

  /// The goal of a check-in or of a "four weeks left" fresh start.
  final String? goalId;

  /// The answer, as an option id (the check-in: `lighter`, `keep_going`).
  final String? choice;

  /// The day of a fresh start taken (only for [PlanPromptKind.freshStart]).
  final DateTime? freshStartOn;

  /// When it was first recorded (UTC): when the prompt was shown.
  final DateTime createdAt;

  /// Last change (UTC), last-write-wins.
  final DateTime updatedAt;

  /// Tombstone (UTC); `null` when alive.
  final DateTime? deletedAt;

  PlanPrompt({
    required this.promptKey,
    required this.kind,
    String? id,
    this.projectId,
    this.goalId,
    this.choice,
    DateTime? freshStartOn,
    required DateTime createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) : id = id ?? idFor(promptKey),
       freshStartOn = freshStartOn == null ? null : dateOnly(freshStartOn),
       createdAt = createdAt.toUtc(),
       updatedAt = (updatedAt ?? createdAt).toUtc(),
       deletedAt = deletedAt?.toUtc();

  /// The record for a bad-day prompt id (`BadDayPrompt.id`), or `null` when
  /// the id is not one of the known shapes.
  static PlanPrompt? shown(
    String promptKey, {
    required DateTime at,
    String? projectId,
    String? goalId,
  }) {
    final kind = kindOfKey(promptKey);
    if (kind == null || kind == PlanPromptKind.freshStart) return null;
    if (!isValidKey(promptKey)) return null;
    return PlanPrompt(
      promptKey: promptKey,
      kind: kind,
      projectId: projectId,
      goalId: goalId,
      createdAt: at,
    );
  }

  /// The record of a fresh start taken on [day].
  factory PlanPrompt.freshStartTaken(DateTime day, {required DateTime at}) =>
      PlanPrompt(
        promptKey: freshStartKey(day),
        kind: PlanPromptKind.freshStart,
        freshStartOn: day,
        createdAt: at,
      );

  /// The stable id of [promptKey] (UUID v5 in the URL namespace).
  static String idFor(String promptKey) => const Uuid().v5(
    Namespace.url.value,
    'https://perseveo.csmf.ro/plan-prompts/$promptKey',
  );

  static String freshStartKey(DateTime day) =>
      '${PlanPromptKind.freshStart.wire}|${dateKey(dateOnly(day))}';

  /// The kind named by the key's first part.
  static PlanPromptKind? kindOfKey(String promptKey) {
    final i = promptKey.indexOf('|');
    return PlanPromptKind.fromWire(i < 0 ? null : promptKey.substring(0, i));
  }

  static final _keyPattern = RegExp(r'^[a-z][a-z_]*(\|[A-Za-z0-9_-]{1,64}){1,4}$');

  /// Whether the server accepts [promptKey] (same rule as the migration).
  static bool isValidKey(String promptKey) =>
      promptKey.length <= maxKeyLength && _keyPattern.hasMatch(promptKey);

  bool get isDeleted => deletedAt != null;

  PlanPrompt copyWith({
    String? Function()? choice,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
  }) => PlanPrompt(
    id: id,
    promptKey: promptKey,
    kind: kind,
    projectId: projectId,
    goalId: goalId,
    choice: choice != null ? choice() : this.choice,
    freshStartOn: freshStartOn,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
  );

  /// Contract JSON (supabase/API.md "plan-prompts").
  Map<String, dynamic> toJson() => {
    'id': id,
    'promptKey': promptKey,
    'kind': kind.wire,
    'projectId': projectId,
    'goalId': goalId,
    'choice': choice,
    'freshStartOn': freshStartOn == null ? null : dateKey(freshStartOn!),
    'createdAt': formatTimestamp(createdAt),
    'updatedAt': formatTimestamp(updatedAt),
    'deletedAt': formatOptionalTimestamp(deletedAt),
  };

  factory PlanPrompt.fromJson(Map<String, dynamic> json) {
    final kind = PlanPromptKind.fromWire(json['kind'] as String?);
    if (kind == null) {
      throw FormatException('Unknown plan prompt kind: ${json['kind']}');
    }
    final day = json['freshStartOn'] as String?;
    return PlanPrompt(
      id: json['id'] as String,
      promptKey: json['promptKey'] as String,
      kind: kind,
      projectId: json['projectId'] as String?,
      goalId: json['goalId'] as String?,
      choice: json['choice'] as String?,
      freshStartOn: day == null ? null : parseDateKey(day),
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      deletedAt: parseOptionalTimestamp(json['deletedAt']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlanPrompt &&
      other.id == id &&
      other.promptKey == promptKey &&
      other.kind == kind &&
      other.projectId == projectId &&
      other.goalId == goalId &&
      other.choice == choice &&
      other.freshStartOn == freshStartOn &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(
    id,
    promptKey,
    kind,
    projectId,
    goalId,
    choice,
    freshStartOn,
    createdAt,
    updatedAt,
    deletedAt,
  );

  @override
  String toString() => 'PlanPrompt($promptKey, ${kind.wire})';
}
