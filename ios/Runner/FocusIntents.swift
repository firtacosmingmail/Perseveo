// "Start focus" and "End focus" App Intents (iOS 16+), for "Silence my phone
// during focus" (docs/FOCUS.md "Silence my phone").
//
// iOS does not let apps turn a Focus (Do Not Disturb) on or off. These
// intents let the user chain Perseveo with Shortcuts' own "Set Focus" action
// (the in-app "Set up with Shortcuts" guide explains how). Each one opens the
// app and hands Flutter a perseveo:// deep link, which the existing router
// handles (lib/features/widgets_bridge/widget_links.dart):
//   perseveo://focus/start → /focus/start: today's current or next block
//   perseveo://focus/end   → /focus/end: finishes the running session
//
// Runner target only (not the widget extension).

import AppIntents
import UIKit

@available(iOS 16, *)
enum FocusIntentLinks {
  static let start = URL(string: "perseveo://focus/start")!
  static let end = URL(string: "perseveo://focus/end")!

  /// The app is in the foreground (openAppWhenRun); opening its own scheme
  /// goes through FlutterAppDelegate's deep link handling.
  @MainActor
  static func open(_ url: URL) async {
    _ = await UIApplication.shared.open(url)
  }
}

@available(iOS 16, *)
struct StartFocusIntent: AppIntent {
  static var title: LocalizedStringResource = "Start focus"
  static var description = IntentDescription(
    "Opens Perseveo and starts your current or next time block.")
  static var openAppWhenRun: Bool = true

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult {
    await FocusIntentLinks.open(FocusIntentLinks.start)
    return .result()
  }
}

@available(iOS 16, *)
struct EndFocusIntent: AppIntent {
  static var title: LocalizedStringResource = "End focus"
  static var description = IntentDescription(
    "Opens Perseveo and finishes the running focus session.")
  static var openAppWhenRun: Bool = true

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult {
    await FocusIntentLinks.open(FocusIntentLinks.end)
    return .result()
  }
}

/// Makes both intents show up in the Shortcuts app (and Siri / Spotlight).
@available(iOS 16, *)
struct PerseveoShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: StartFocusIntent(),
      phrases: [
        "Start focus in \(.applicationName)",
        "Start a \(.applicationName) focus",
      ],
      shortTitle: "Start focus",
      systemImageName: "timer"
    )
    AppShortcut(
      intent: EndFocusIntent(),
      phrases: [
        "End focus in \(.applicationName)",
        "End my \(.applicationName) focus",
      ],
      shortTitle: "End focus",
      systemImageName: "stop.circle"
    )
  }
}
