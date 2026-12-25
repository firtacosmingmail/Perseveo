import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_recheck.dart';

void main() {
  final setup = DateTime(2026, 12, 1, 9);
  DateTime day(int n, [int hour = 9]) =>
      DateTime(setup.year, setup.month, setup.day + n, hour);

  group('findReminderIssues', () {
    test('all fine, or nothing known: no issue', () {
      expect(
        findReminderIssues(
          ReminderHealthSnapshot(
            notificationsEnabled: true,
            exactAlarmsAllowed: true,
            ignoringBatteryOptimizations: true,
            plannedIds: const {1, 2},
            pendingIds: const {2, 3},
          ),
          setupAt: setup,
        ),
        isEmpty,
      );
      expect(
        findReminderIssues(const ReminderHealthSnapshot(), setupAt: setup),
        isEmpty,
      );
    });

    test('notifications off hides everything else', () {
      expect(
        findReminderIssues(
          const ReminderHealthSnapshot(
            notificationsEnabled: false,
            exactAlarmsAllowed: false,
            ignoringBatteryOptimizations: false,
            plannedIds: {1},
          ),
          setupAt: setup,
        ),
        [ReminderIssue.notificationsOff],
      );
    });

    test('planned reminders the system no longer has', () {
      final s = ReminderHealthSnapshot(
        notificationsEnabled: true,
        plannedIds: const {1, 2},
        pendingIds: const {99},
      );
      expect(findReminderIssues(s, setupAt: setup), [
        ReminderIssue.notScheduled,
      ]);
      // Nothing planned (all toggles off) or not checked: no issue.
      expect(
        findReminderIssues(
          const ReminderHealthSnapshot(plannedIds: {}),
          setupAt: setup,
        ),
        isEmpty,
      );
      expect(
        findReminderIssues(
          const ReminderHealthSnapshot(plannedIds: null),
          setupAt: setup,
        ),
        isEmpty,
      );
    });

    test('exact alarms off', () {
      expect(
        findReminderIssues(
          const ReminderHealthSnapshot(exactAlarmsAllowed: false),
          setupAt: setup,
        ),
        [ReminderIssue.exactAlarmsOff],
      );
    });

    test('battery optimisation only counts without a delivery since setup', () {
      ReminderHealthSnapshot battery(DateTime? delivered) =>
          ReminderHealthSnapshot(
            ignoringBatteryOptimizations: false,
            lastDeliveredAt: delivered,
          );
      expect(findReminderIssues(battery(null), setupAt: setup), [
        ReminderIssue.batteryOptimised,
      ]);
      // The setup test itself does not count.
      expect(findReminderIssues(battery(setup), setupAt: setup), [
        ReminderIssue.batteryOptimised,
      ]);
      expect(findReminderIssues(battery(day(4)), setupAt: setup), isEmpty);
    });
  });

  group('RecheckState', () {
    final base = RecheckState.initial.withSetup(setup);

    test('never due without a setup, due from day 10', () {
      expect(RecheckState.initial.isDue(day(30)), isFalse);
      expect(base.isDue(day(9)), isFalse);
      expect(base.isDue(day(10, 8)), isFalse);
      expect(base.isDue(day(10)), isTrue);
      expect(base.isDue(day(14)), isTrue);
    });

    test('withSetup keeps the first setup time', () {
      expect(base.withSetup(day(5)).setupAt, setup);
    });

    test('a clean check finishes it for good', () {
      final done = base.afterCheck(const [], day(10));
      expect(done.phase, RecheckPhase.done);
      expect(done.showWarning, isFalse);
      expect(done.isDue(day(40)), isFalse);
    });

    test('found problems: one warning, dismissible, shown once more only '
        'if still broken a few days later', () {
      final warn = base.afterCheck(const [
        ReminderIssue.notificationsOff,
      ], day(10));
      expect(warn.showWarning, isTrue);
      expect(warn.shows, 1);
      // While shown, every start re-checks (a fix hides it).
      expect(warn.isDue(day(10)), isTrue);

      final dismissed = warn.dismiss(day(11));
      expect(dismissed.showWarning, isFalse);
      expect(dismissed.phase, RecheckPhase.dismissed);
      expect(dismissed.isDue(day(13)), isFalse);
      expect(dismissed.isDue(day(14)), isTrue);

      final again = dismissed.afterCheck(const [
        ReminderIssue.notificationsOff,
      ], day(14));
      expect(again.showWarning, isTrue);
      expect(again.shows, 2);

      final last = again.dismiss(day(14));
      expect(last.phase, RecheckPhase.done);
      expect(last.isDue(day(60)), isFalse);
    });

    test('fixed after a dismissal: not shown again', () {
      final dismissed = base
          .afterCheck(const [ReminderIssue.exactAlarmsOff], day(10))
          .dismiss(day(10));
      expect(dismissed.afterCheck(const [], day(13)).phase, RecheckPhase.done);
    });

    test('fixed while shown: the warning goes away', () {
      final warn = base.afterCheck(const [
        ReminderIssue.exactAlarmsOff,
      ], day(10));
      expect(warn.afterCheck(const [], day(10)).showWarning, isFalse);
    });

    test('cleared reminders stay on the warning until dismissed', () {
      final warn = base.afterCheck(const [ReminderIssue.notScheduled], day(10));
      // The app re-planned them; a later check cannot see the problem.
      final later = warn.afterCheck(const [], day(10));
      expect(later.showWarning, isTrue);
      expect(later.issues, [ReminderIssue.notScheduled]);
      final mixed = warn.afterCheck(const [
        ReminderIssue.notificationsOff,
      ], day(10));
      expect(mixed.issues, [
        ReminderIssue.notificationsOff,
        ReminderIssue.notScheduled,
      ]);
    });

    test('JSON round trip', () {
      final s = base
          .afterCheck(const [
            ReminderIssue.batteryOptimised,
            ReminderIssue.exactAlarmsOff,
          ], day(10))
          .dismiss(day(11));
      expect(RecheckState.fromJson(s.toJson()), s);
      expect(
        RecheckState.fromJson(const {'phase': 'nonsense'}),
        RecheckState.initial,
      );
    });
  });
}
