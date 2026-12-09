/// "Silence my phone during focus" (docs/FOCUS.md "Silence my phone"): the
/// platform boundary. Android turns Do Not Disturb on and off natively
/// (`FocusDnd.kt`, MethodChannel [kFocusDndChannel]); iOS cannot, so it only
/// opens the Shortcuts app for the user's own automation; the web has none.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The MethodChannel shared by the Android (`MainActivity`) and iOS
/// (`AppDelegate`) sides.
const kFocusDndChannel = 'ro.csm.perseveo/focus_dnd';

/// What the platform can do for "Silence my phone during focus".
enum FocusSilencePlatform {
  /// Android: the app turns Do Not Disturb on itself (needs the Do Not
  /// Disturb access, `ACCESS_NOTIFICATION_POLICY`).
  android,

  /// iOS: the app cannot change Focus; the user builds a Shortcuts
  /// automation on the "Start focus" / "End focus" App Intents.
  ios,

  /// Web and desktop: the setting is hidden.
  unsupported;

  static FocusSilencePlatform get current {
    if (kIsWeb) return unsupported;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => ios,
      _ => unsupported,
    };
  }
}

/// Outcome of [FocusDnd.enable].
enum FocusDndResult {
  /// Do Not Disturb is on (turned on now, or already on by us).
  on,

  /// Do Not Disturb is off (or was never ours to touch).
  off,

  /// Android older than 15: the user had Do Not Disturb on already, so the
  /// app left it alone (and will not turn it off at the end).
  userDnd,

  /// The Do Not Disturb access is missing; nothing changed.
  noAccess,

  /// The platform does not support it (iOS, web) or the call failed.
  unsupported;

  static FocusDndResult parse(Object? raw) => FocusDndResult.values.firstWhere(
    (r) => r.name == raw,
    orElse: () => FocusDndResult.unsupported,
  );
}

/// Turns Do Not Disturb on for a focus session and back off.
///
/// Implementations never throw for platform problems; they log and report
/// [FocusDndResult.unsupported].
abstract interface class FocusDnd {
  /// Whether the app may change Do Not Disturb (Android: the notification
  /// policy access). `null` where the question does not apply.
  Future<bool?> hasAccess();

  /// Opens the system screen where the user grants the access (Android).
  Future<void> openAccessSettings();

  /// Turns Do Not Disturb on until [until] (the session's planned end).
  /// Android also arms a native alarm at [until] that turns it back off,
  /// so the restore does not depend on the app being alive. Idempotent:
  /// calling it again moves the end.
  Future<FocusDndResult> enable({required DateTime until});

  /// Turns Do Not Disturb back off, restoring the user's previous state.
  /// Only undoes what [enable] did (a DND the user turned on is kept).
  Future<FocusDndResult> disable();

  /// Opens the Shortcuts app (iOS, `shortcuts://`). Returns whether it
  /// opened.
  Future<bool> openShortcuts();
}

/// The real platform side, over [kFocusDndChannel].
class MethodChannelFocusDnd implements FocusDnd {
  final MethodChannel _channel;

  MethodChannelFocusDnd([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel(kFocusDndChannel);

  Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('Focus DND: $method failed: $e');
      return null;
    }
  }

  @override
  Future<bool?> hasAccess() => _call<bool>('hasAccess');

  @override
  Future<void> openAccessSettings() => _call<void>('openAccessSettings');

  @override
  Future<FocusDndResult> enable({required DateTime until}) async =>
      FocusDndResult.parse(
        await _call<String>('enable', {
          'endAtMs': until.toUtc().millisecondsSinceEpoch,
        }),
      );

  @override
  Future<FocusDndResult> disable() async =>
      FocusDndResult.parse(await _call<String>('disable'));

  @override
  Future<bool> openShortcuts() async =>
      await _call<bool>('openShortcuts') ?? false;
}

/// Web / desktop: does nothing.
class NoopFocusDnd implements FocusDnd {
  const NoopFocusDnd();

  @override
  Future<bool?> hasAccess() async => null;

  @override
  Future<void> openAccessSettings() async {}

  @override
  Future<FocusDndResult> enable({required DateTime until}) async =>
      FocusDndResult.unsupported;

  @override
  Future<FocusDndResult> disable() async => FocusDndResult.unsupported;

  @override
  Future<bool> openShortcuts() async => false;
}

/// For tests: records every call; [access] and [userDnd] steer the answers.
class FakeFocusDnd implements FocusDnd {
  bool? access;

  /// The user turned Do Not Disturb on themselves (Android < 15 path).
  bool userDnd;

  /// Whether Do Not Disturb is on because of us.
  bool isOn = false;
  DateTime? until;
  final List<String> calls = [];

  FakeFocusDnd({this.access = true, this.userDnd = false});

  @override
  Future<bool?> hasAccess() async {
    calls.add('hasAccess');
    return access;
  }

  @override
  Future<void> openAccessSettings() async => calls.add('openAccessSettings');

  @override
  Future<FocusDndResult> enable({required DateTime until}) async {
    calls.add('enable');
    if (access != true) return FocusDndResult.noAccess;
    if (userDnd && !isOn) return FocusDndResult.userDnd;
    isOn = true;
    this.until = until;
    return FocusDndResult.on;
  }

  @override
  Future<FocusDndResult> disable() async {
    calls.add('disable');
    isOn = false;
    until = null;
    return FocusDndResult.off;
  }

  @override
  Future<bool> openShortcuts() async {
    calls.add('openShortcuts');
    return true;
  }
}
