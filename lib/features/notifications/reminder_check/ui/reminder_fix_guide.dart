import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../projects/notifications/project_notifications_providers.dart';
import '../../notifications_providers.dart';
import '../../scheduler/notification_scheduler.dart';
import '../reminder_check_providers.dart';
import '../reminder_health.dart';
import '../reminder_recheck.dart';

/// Calm, one-line explanation of [issue] (Today warning, check screen).
String reminderIssueMessage(ReminderIssue issue) => switch (issue) {
  ReminderIssue.notificationsOff =>
    'Notifications are off for Perseveo, so reminders cannot reach you.',
  ReminderIssue.notScheduled =>
    'Your phone cleared some reminders. They are set again; a battery '
        'setting can keep it from happening.',
  ReminderIssue.exactAlarmsOff =>
    '"Alarms & reminders" is off, so reminders may come late.',
  ReminderIssue.batteryOptimised =>
    'Battery saving may be holding reminders back.',
};

/// "If reminders don't arrive": the platform's steps, each with the system
/// screen that fixes it where the system allows a link (docs/NOTIFICATIONS.md
/// "Reminder check"). Android shows what it can read (notifications,
/// "Alarms & reminders", battery optimisation), re-read when the app comes
/// back from the system settings.
class ReminderFixGuide extends ConsumerStatefulWidget {
  const ReminderFixGuide({super.key});

  @override
  ConsumerState<ReminderFixGuide> createState() => _ReminderFixGuideState();
}

class _ReminderFixGuideState extends ConsumerState<ReminderFixGuide> {
  AppLifecycleListener? _lifecycle;
  bool? _enabled;
  bool? _exact;
  bool? _battery;
  bool _samsung = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final probe = ref.read(reminderHealthProvider);
    final scheduler = ref.read(projectNotificationSchedulerProvider);
    final enabled = await probe.notificationsEnabled();
    final exact = scheduler is ExactAlarmAccess
        ? await (scheduler as ExactAlarmAccess).canScheduleExactAlarms()
        : null;
    final battery = await probe.ignoringBatteryOptimizations();
    final samsung = await probe.isSamsung();
    if (!mounted) return;
    setState(() {
      _enabled = enabled;
      _exact = exact;
      _battery = battery;
      _samsung = samsung;
    });
  }

  Future<void> _allowExactAlarms() async {
    final scheduler = ref.read(projectNotificationSchedulerProvider);
    if (scheduler is ExactAlarmAccess) {
      await (scheduler as ExactAlarmAccess).requestExactAlarms();
    }
    ref.invalidate(exactAlarmsAllowedProvider);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final probe = ref.read(reminderHealthProvider);
    final steps = switch (ref.watch(reminderPlatformProvider)) {
      ReminderPlatform.ios => [
        _Step(
          key: const ValueKey('reminder-fix-notifications'),
          emoji: '🔔',
          title: 'Notifications for Perseveo',
          body:
              'Allow Notifications, with Lock Screen and Banners on. Set '
              'Notification Delivery to "Immediate Delivery".',
          ok: _enabled,
          actionLabel: 'Open notification settings',
          onAction: probe.openNotificationSettings,
        ),
        const _Step(
          key: ValueKey('reminder-fix-focus'),
          emoji: '🌙',
          title: 'Focus modes',
          body:
              'A Focus (Do Not Disturb, Sleep, Work…) holds reminders '
              'back. In Settings › Focus, open each Focus you use and add '
              'Perseveo under Allowed Apps. If you set up "Silence my phone '
              'during focus" with Shortcuts, allow Perseveo in that Focus '
              'too, so "Block done" still reaches you.',
        ),
        const _Step(
          key: ValueKey('reminder-fix-summary'),
          emoji: '🗞️',
          title: 'Scheduled Summary',
          body:
              'If Perseveo is in your Scheduled Summary, its reminders wait '
              'for the summary. In Settings › Notifications › Scheduled '
              'Summary, turn Perseveo off.',
        ),
      ],
      ReminderPlatform.android => [
        _Step(
          key: const ValueKey('reminder-fix-notifications'),
          emoji: '🔔',
          title: 'Notifications for Perseveo',
          body: 'Allow notifications, and keep "Habit reminders" on.',
          ok: _enabled,
          actionLabel: 'Open notification settings',
          onAction: probe.openNotificationSettings,
        ),
        if (_exact != null)
          _Step(
            key: const ValueKey('reminder-fix-exact-alarms'),
            emoji: '⏰',
            title: 'Alarms & reminders',
            body:
                'Lets reminders arrive on the minute instead of a little '
                'late.',
            ok: _exact,
            actionLabel: 'Allow',
            onAction: _allowExactAlarms,
          ),
        _Step(
          key: const ValueKey('reminder-fix-battery'),
          emoji: '🔋',
          title: 'Battery',
          body: _samsung
              ? 'Samsung puts apps to sleep. In Settings › Battery › '
                    'Background usage limits, remove Perseveo from '
                    '"Sleeping apps" and "Deep sleeping apps". Then set '
                    "Perseveo's battery use to Unrestricted."
              : "Set Perseveo's battery use to Unrestricted (or \"Not "
                    'optimised"), so your phone does not hold reminders '
                    'back.',
          ok: _battery,
          okLabel: 'Unrestricted',
          offLabel: 'Optimised',
          actionLabel: 'Open battery settings',
          onAction: probe.openBatterySettings,
        ),
        _Step(
          key: const ValueKey('reminder-fix-dnd'),
          emoji: '🌙',
          title: 'Do Not Disturb',
          body:
              'Do Not Disturb holds reminders back. Turn it off, or add '
              'Perseveo to the apps that may still notify you.',
          actionLabel: 'Open Do Not Disturb',
          onAction: probe.openDndSettings,
        ),
      ],
      ReminderPlatform.other => const <Widget>[],
    };
    return Column(
      key: const ValueKey('reminder-fix-guide'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: steps,
    );
  }
}

class _Step extends StatelessWidget {
  final String emoji;
  final String title;
  final String body;

  /// Known state: `true` fine, `false` needs a look, `null` unknown.
  final bool? ok;
  final String okLabel;
  final String offLabel;
  final String? actionLabel;
  final Future<void> Function()? onAction;

  const _Step({
    super.key,
    required this.emoji,
    required this.title,
    required this.body,
    this.ok,
    this.okLabel = 'On',
    this.offLabel = 'Off',
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    if (ok != null)
                      Text(
                        ok! ? okLabel : offLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: ok! ? scheme.primary : scheme.error,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (actionLabel != null && onAction != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 0),
                      ),
                      onPressed: onAction,
                      child: Text(actionLabel!),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
