import AppIntents
import Flutter
import UIKit
import UserNotifications
import home_widget

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // flutter_local_notifications: deliver reminders while the app is in the
    // foreground and route taps back to Flutter.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    // Home-screen widget check-offs (iOS 17+, HabitToggleIntent): the headless
    // engine home_widget starts for the background callback needs the plugins
    // too, or the Dart callback cannot reach the shared storage
    // (docs/WIDGETS.md).
    if #available(iOS 17, *) {
      HomeWidgetBackgroundWorker.setPluginRegistrantCallback { registry in
        GeneratedPluginRegistrant.register(with: registry)
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // UIScene lifecycle (required by the iOS 27 SDK): the implicit engine is
  // created by FlutterSceneDelegate, so plugins and the app's own channels
  // are registered here rather than in didFinishLaunching.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerFocusDndChannel(engineBridge.pluginRegistry)
    registerPomodoroChannel(engineBridge.pluginRegistry)
  }

  /// The in-app Pomodoro view's Stop (lib/features/pomodoro/pomodoro_service.dart):
  /// the app clears the shared state itself; here the widget's pending (or
  /// delivered) "Pomodoro done" notification is removed. Same identifier as
  /// PomodoroWidget.swift (`perseveo.pomodoro`).
  private func registerPomodoroChannel(_ registry: FlutterPluginRegistry) {
    guard let registrar = registry.registrar(forPlugin: "PerseveoPomodoro") else { return }
    let channel = FlutterMethodChannel(
      name: "ro.csm.perseveo/pomodoro", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "cancel":
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["perseveo.pomodoro"])
        center.removeDeliveredNotifications(withIdentifiers: ["perseveo.pomodoro"])
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// "Silence my phone during focus" (lib/features/focus/silence/focus_dnd.dart):
  /// iOS cannot change Focus, so the channel only opens the Shortcuts app for
  /// the "Set up with Shortcuts" guide. Android implements the rest.
  private func registerFocusDndChannel(_ registry: FlutterPluginRegistry) {
    guard let registrar = registry.registrar(forPlugin: "PerseveoFocusDnd") else { return }
    let channel = FlutterMethodChannel(
      name: "ro.csm.perseveo/focus_dnd", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "openShortcuts":
        guard let url = URL(string: "shortcuts://") else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

/// Lets the system wake the (suspended or terminated) app in the background to
/// run HabitToggleIntent, as home_widget documents. Declared here, not in
/// HabitToggleIntent.swift: that file is also compiled into the widget
/// extension, where ForegroundContinuableIntent is unavailable; there, Xcode
/// 27 failed the release archive ("'HabitToggleIntent' is only available in
/// iOS 17 or newer") despite `@available(iOSApplicationExtension, unavailable)`.
@available(iOS 17, *)
extension HabitToggleIntent: ForegroundContinuableIntent {}
