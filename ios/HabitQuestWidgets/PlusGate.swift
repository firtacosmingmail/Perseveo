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

/// "Unlock with Plus" with a lock, in a soft capsule.
struct PlusLockLine: View {
  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: "lock.fill")
      Text("Unlock with Plus").lineLimit(1)
    }
    .font(.footnote.weight(.semibold))
    .foregroundStyle(WidgetPalette.brand)
    .padding(.horizontal, 12)
    .padding(.vertical, 4)
    .background(Capsule().fill(WidgetPalette.card))
  }
}

/// The timer widgets' locked face (Pomodoro, Focus; docs/WIDGETS.md "Plus
/// gate" > "Timer widgets"): the title, the lock line and, BENEATH it, a
/// static dimmed sample time. No `Text(timerInterval:)`, no buttons:
/// nothing counts, nothing starts. Every tap opens the Plus screen.
struct LockedTimerView: View {
  @Environment(\.widgetFamily) private var family
  let kind: String
  let title: String
  let sampleTime: String

  /// [minutes] as a timer face: "50:00", "5:00", or "1:30:00" from an hour.
  static func sampleTime(minutes: Int) -> String {
    let m = max(0, minutes)
    return m >= 60 ? String(format: "%d:%02d:00", m / 60, m % 60) : String(format: "%d:00", m)
  }

  /// The Focus widget's locked sample (a classic 25-minute session).
  static let focusSampleMinutes = 25

  var body: some View {
    Group {
      if family == .systemMedium {
        HStack(spacing: 12) {
          RoundedRectangle(cornerRadius: 3).fill(Color.secondary.opacity(0.4)).frame(width: 6)
          VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            PlusLockLine()
            time.font(.system(size: 34, weight: .bold, design: .rounded))
          }
          Spacer(minLength: 0)
        }
      } else {
        VStack(spacing: 6) {
          Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
          PlusLockLine()
          time.font(.system(size: 30, weight: .bold, design: .rounded))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Locked. Unlock with Perseveo Plus.")
    .widgetURL(PlusGate.lockedURL(kind))
  }

  private var time: some View {
    Text(sampleTime)
      .monospacedDigit()
      .foregroundStyle(.secondary)
      .opacity(0.6)
      .lineLimit(1)
      .minimumScaleFactor(0.6)
  }
}

/// Replaces a widget's `widgetURL`: unlocked, [url]; locked, the calm
/// preview: the lock line at the top and, BENEATH it, the sample content
/// dimmed and disabled (nothing is drawn over the sample's text), every tap
/// opening `perseveo://plus?widget=<kind>`. The timer widgets use
/// [LockedTimerView] instead (a sample must never count). Apply it INSTEAD
/// of `.widgetURL` (two `widgetURL`s are undefined behaviour).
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
        VStack(spacing: 6) {
          PlusLockLine()
          content
            .disabled(true)
            .opacity(0.35)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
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
