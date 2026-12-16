import '../../../core/utils/dates.dart';
import '../../../data/sync/string_store.dart';

/// Device-local memory of the bad-day kit (docs/PROJECTS.md "Bad-day
/// kit"): which prompts were already shown (`BadDayPrompt.id`: a lighter
/// plan per run of sessions, the check-in per goal, a fresh start per
/// boundary) and the day of the last fresh start taken.
///
/// Not synced (no backend change): another device may show a prompt once
/// more, and a fresh start only hides sessions on this device.
class BadDayStore {
  static const boxName = 'bad_day_kit';

  static const _shownPrefix = 'shown:';
  static const _freshStartKey = 'fresh_start';

  final StringStore _store;

  BadDayStore(this._store);

  bool wasShown(String promptId) =>
      _store.get('$_shownPrefix$promptId') != null;

  Future<void> markShown(String promptId) =>
      _store.put('$_shownPrefix$promptId', '1');

  /// The day the last fresh start was taken (sessions that did not happen
  /// before it are hidden), or `null`.
  DateTime? get freshStart {
    final v = _store.get(_freshStartKey);
    if (v == null) return null;
    try {
      return parseDateKey(v);
    } on FormatException {
      return null;
    }
  }

  Future<void> setFreshStart(DateTime day) =>
      _store.put(_freshStartKey, dateKey(dateOnly(day)));

  Future<void> clear() => _store.clear();
}
