/// The platform side of the reminder check (docs/NOTIFICATIONS.md
/// "Reminder check"): what the system says about Perseveo's notifications,
/// and the system screens that fix them.
///
/// Android uses flutter_local_notifications plus the app's own channel
/// [kReminderSettingsChannel] (`MainActivity.kt`: battery optimisation, the
/// battery and Do Not Disturb screens); iOS only needs the plugin.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../projects/notifications/project_notification_planner.dart'
    show isProjectNotificationId;
import '../reminder_ids.dart';

/// The MethodChannel of the Android side (`MainActivity.kt`).
const kReminderSettingsChannel = 'ro.csm.perseveo/reminder_settings';

/// Which fix guidance applies.
enum ReminderPlatform {
  android,
  ios,

  /// Web and desktop: no reminder check.
  other;

  static ReminderPlatform get current {
    if (kIsWeb) return other;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => ios,
      _ => other,
    };
  }

  /// The `platform` analytics property.
  static String get analyticsName {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => 'other',
    };
  }
}

/// Reads the reminder-related system state and opens the system screens.
/// Implementations never throw; `null` means unknown / not applicable.
abstract interface class ReminderHealthProbe {
  /// Whether Perseveo may show notifications.
  Future<bool?> notificationsEnabled();

  /// Android: whether Perseveo is exempt from battery optimisation.
  Future<bool?> ignoringBatteryOptimizations();

  /// How many habit / Projects reminders are on screen right now (Android
  /// status bar, iOS Notification Centre): proof that reminders arrive.
  Future<int?> shownReminderCount();

  /// Android: whether the phone is a Samsung (its "Sleeping apps" list).
  Future<bool> isSamsung();

  /// The system notification settings of Perseveo.
  Future<void> openNotificationSettings();

  /// Android: the battery optimisation list (or the app's details).
  Future<void> openBatterySettings();

  /// Android: the Do Not Disturb settings.
  Future<void> openDndSettings();
}

/// The real probe.
class PlatformReminderHealth implements ReminderHealthProbe {
  final FlutterLocalNotificationsPlugin _plugin;
  final MethodChannel _channel;

  PlatformReminderHealth({
    FlutterLocalNotificationsPlugin? plugin,
    MethodChannel? channel,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _channel = channel ?? const MethodChannel(kReminderSettingsChannel);

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  Future<T?> _guard<T>(String what, Future<T?> Function() call) async {
    try {
      return await call();
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('Reminder check: $what failed: $e');
      return null;
    }
  }

  @override
  Future<bool?> notificationsEnabled() => _guard('permission', () async {
    final android = _android;
    if (android != null) return android.areNotificationsEnabled();
    final ios = _ios;
    if (ios != null) return (await ios.checkPermissions())?.isEnabled;
    return null;
  });

  @override
  Future<bool?> ignoringBatteryOptimizations() async {
    if (_android == null) return null;
    return _guard(
      'battery',
      () => _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations'),
    );
  }

  @override
  Future<int?> shownReminderCount() => _guard('active', () async {
    if (_android == null && _ios == null) return null;
    final active = await _plugin.getActiveNotifications();
    return active.where((n) {
      final id = n.id;
      return id != null &&
          (isHabitReminderId(id) || isProjectNotificationId(id));
    }).length;
  });

  @override
  Future<bool> isSamsung() async {
    if (_android == null) return false;
    final maker = await _guard(
      'manufacturer',
      () => _channel.invokeMethod<String>('manufacturer'),
    );
    return (maker ?? '').toLowerCase().contains('samsung');
  }

  @override
  Future<void> openNotificationSettings() async {
    await _guard<bool>('settings', () async {
      final android = _android;
      if (android != null) return android.openAppNotificationSettings();
      return _ios?.openAppNotificationSettings();
    });
  }

  @override
  Future<void> openBatterySettings() async {
    if (_android == null) return;
    await _guard(
      'battery settings',
      () => _channel.invokeMethod<void>('openBatterySettings'),
    );
  }

  @override
  Future<void> openDndSettings() async {
    if (_android == null) return;
    await _guard(
      'dnd settings',
      () => _channel.invokeMethod<void>('openDndSettings'),
    );
  }
}

/// Web / desktop.
class NoopReminderHealth implements ReminderHealthProbe {
  const NoopReminderHealth();

  @override
  Future<bool?> notificationsEnabled() async => null;

  @override
  Future<bool?> ignoringBatteryOptimizations() async => null;

  @override
  Future<int?> shownReminderCount() async => null;

  @override
  Future<bool> isSamsung() async => false;

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> openBatterySettings() async {}

  @override
  Future<void> openDndSettings() async {}
}

/// For tests: answers from its fields, records the screens opened.
class FakeReminderHealth implements ReminderHealthProbe {
  bool? enabled;
  bool? ignoringBattery;
  int? shown;
  bool samsung;
  final List<String> opened = [];

  FakeReminderHealth({
    this.enabled = true,
    this.ignoringBattery,
    this.shown,
    this.samsung = false,
  });

  @override
  Future<bool?> notificationsEnabled() async => enabled;

  @override
  Future<bool?> ignoringBatteryOptimizations() async => ignoringBattery;

  @override
  Future<int?> shownReminderCount() async => shown;

  @override
  Future<bool> isSamsung() async => samsung;

  @override
  Future<void> openNotificationSettings() async => opened.add('notifications');

  @override
  Future<void> openBatterySettings() async => opened.add('battery');

  @override
  Future<void> openDndSettings() async => opened.add('dnd');
}
