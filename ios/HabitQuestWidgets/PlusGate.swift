import SwiftUI
import WidgetKit

/// The Plus gate of the widgets (docs/WIDGETS.md "Plus gate"). The app
/// decides and writes `widgetsLocked` into the snapshot (true only when the
/// build can sell Plus AND the account is not on Plus, trial included); the
/// widgets only read that flag. A missing field (an older snapshot, the
/// redraw right after an update) or no snapshot means NOT locked.
enum PlusGate {
  static let kindTodayHabits = "today_habits"
  static let kindWorkSplit = "work_split"
  static let kindFocus = "focus"
  static let kindPomodoro = "pomodoro"

  private struct Gate: Decodable {
    let widgetsLocked: Bool?
  }

  /// Pure: the flag in [json]; unreadable or missing = not locked.
  static func isLocked(snapshotJSON json: String?) -> Bool {
    guard let data = json?.data(using: .utf8),
      let gate = try? JSONDecoder().decode(Gate.self, from: data)
    else { return false }
    return gate.widgetsLocked ?? false
  }

  /// Reads the snapshot in the App Group.
  static func isLocked() -> Bool {
    isLocked(
      snapshotJSON: UserDefaults(suiteName: WidgetConstants.appGroupId)?
        .string(forKey: WidgetConstants.snapshotKey))
  }

  /// What a locked widget of [kind] opens: the Plus screen.
  static func lockedURL(_ kind: String) -> URL {
    URL(string: "perseveo://plus?widget=\(kind)")!
  }
}

/// Replaces a widget's `widgetURL`: unlocked, [url]; locked, the calm
/// preview (the sample content dimmed and disabled, a lock and "Unlock with
/// Plus", every tap opening `perseveo://plus?widget=<kind>`). Apply it
/// INSTEAD of `.widgetURL` (two `widgetURL`s are undefined behaviour).
struct PlusGateModifier: ViewModifier {
  @Environment(\.widgetFamily) private var family
  /// The widget kind when locked, `nil` when not.
  let lockedKind: String?
  let url: URL

  private var isAccessory: Bool {
    switch family {
    case .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge: return false
    default: return true
    }
  }

  func body(content: Content) -> some View {
    if let kind = lockedKind {
      if isAccessory {
        Label("Unlock with Plus", systemImage: "lock.fill")
          .font(.caption)
          .widgetURL(PlusGate.lockedURL(kind))
      } else {
        content
          .disabled(true)
          .opacity(0.35)
          .overlay(
            HStack(spacing: 6) {
              Image(systemName: "lock.fill")
              Text("Unlock with Plus").lineLimit(1)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(WidgetPalette.brand)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(WidgetPalette.card))
          )
          .accessibilityLabel("Locked. Unlock with Perseveo Plus.")
          .widgetURL(PlusGate.lockedURL(kind))
      }
    } else {
      content.widgetURL(url)
    }
  }
}

extension View {
  /// See [PlusGateModifier].
  func plusGate(lockedKind: String?, url: URL) -> some View {
    modifier(PlusGateModifier(lockedKind: lockedKind, url: url))
  }
}
