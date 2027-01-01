import AppIntents
import SwiftUI
import UserNotifications
import WidgetKit

// "Pomodoro" (Plus, iOS 17+; docs/WIDGETS.md "Pomodoro widget").
//
// Start is an interactive Button running `StartPomodoroIntent` inside the
// widget extension: it stores two timestamps in the App Group, schedules a
// local "Pomodoro done" notification for the end and reloads the widget.
// The countdown is `Text(timerInterval:countsDown:)`, so it ticks with no
// app and no reload; a timeline entry at the end switches to "Done". The
// length comes from the widget's Edit menu (`PomodoroConfigurationIntent`,
// default 50 min). The body opens `perseveo://pomodoro` (the in-app view).
// Interactive buttons and AppIntent configurations need iOS 17, so the
// widget is only in the iOS 17 bundle.

enum PomodoroConstants {
  static let kind = "PomodoroWidget"
  static let stateKey = "hq_pomodoro_v1"
  static let eventsKey = "hq_widget_events_v1"
  static let notificationId = "perseveo.pomodoro"
  static let url = URL(string: "perseveo://pomodoro")!
  static let defaultMinutes = 50
  static let maxEvents = 50
}

/// The stored timer (the same JSON the app and Android use).
struct PomodoroState: Codable, Equatable {
  var startedAtMs: Int64
  var lengthSeconds: Int
  var finishedRecorded: Bool = false

  var startedAt: Date { Date(timeIntervalSince1970: Double(startedAtMs) / 1000) }
  var endsAt: Date { startedAt.addingTimeInterval(Double(lengthSeconds)) }
  var minutes: Int { Int((Double(lengthSeconds) / 60).rounded()) }

  func isDone(at date: Date) -> Bool { date >= endsAt }

  static func start(at date: Date, minutes: Int) -> PomodoroState {
    PomodoroState(
      startedAtMs: Int64((date.timeIntervalSince1970 * 1000).rounded()),
      lengthSeconds: min(max(minutes, 1), 180) * 60)
  }
}

/// The App Group storage. The Pomodoro keys are the only ones the widget
/// writes; the snapshot stays read-only.
enum PomodoroStore {
  private static var defaults: UserDefaults? {
    UserDefaults(suiteName: WidgetConstants.appGroupId)
  }

  static func load() -> PomodoroState? {
    guard let json = defaults?.string(forKey: PomodoroConstants.stateKey),
      let data = json.data(using: .utf8),
      let state = try? JSONDecoder().decode(PomodoroState.self, from: data),
      state.lengthSeconds > 0
    else { return nil }
    return state
  }

  static func save(_ state: PomodoroState?) {
    guard let defaults else { return }
    if let state, let data = try? JSONEncoder().encode(state),
      let json = String(data: data, encoding: .utf8)
    {
      defaults.set(json, forKey: PomodoroConstants.stateKey)
    } else {
      defaults.removeObject(forKey: PomodoroConstants.stateKey)
    }
  }

  /// Queues an analytics event for the app (`pomodoro_started` /
  /// `pomodoro_finished`), sent on its next start or resume.
  static func appendEvent(_ event: [String: Any]) {
    guard let defaults else { return }
    var list: [[String: Any]] = []
    if let raw = defaults.string(forKey: PomodoroConstants.eventsKey),
      let data = raw.data(using: .utf8),
      let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
    {
      list = parsed
    }
    list.append(event)
    list = Array(list.suffix(PomodoroConstants.maxEvents))
    if let data = try? JSONSerialization.data(withJSONObject: list),
      let json = String(data: data, encoding: .utf8)
    {
      defaults.set(json, forKey: PomodoroConstants.eventsKey)
    }
  }

  static func nowMs() -> Int64 { Int64((Date().timeIntervalSince1970 * 1000).rounded()) }

  /// A done timer not counted yet is counted once (before it is replaced).
  static func countFinishedIfNeeded(_ state: PomodoroState?, at date: Date) {
    guard let state, !state.finishedRecorded, state.isDone(at: date) else { return }
    appendEvent(["type": "pomodoro_finished", "at": nowMs()])
  }
}

// MARK: - Intents

/// The widget's Edit menu: the length of its Pomodoro.
@available(iOS 17.0, *)
struct PomodoroConfigurationIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Pomodoro"
  static var description = IntentDescription("How long this widget's Pomodoro runs.")

  @Parameter(title: "Minutes", default: 50, inclusiveRange: (1, 180))
  var minutes: Int

  init() {}
}

/// Start: stores the timestamps, schedules "Pomodoro done", reloads.
@available(iOS 17.0, *)
struct StartPomodoroIntent: AppIntent {
  static var title: LocalizedStringResource = "Start Pomodoro"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Minutes")
  var minutes: Int

  init() { minutes = PomodoroConstants.defaultMinutes }

  init(minutes: Int) { self.minutes = minutes }

  func perform() async throws -> some IntentResult {
    // A locked widget never shows the button (LockedTimerView); if an old
    // timeline still has it, starting does nothing.
    if PlusGate.isLocked() { return .result() }
    let now = Date()
    PomodoroStore.countFinishedIfNeeded(PomodoroStore.load(), at: now)
    let state = PomodoroState.start(at: now, minutes: minutes)
    PomodoroStore.save(state)
    PomodoroStore.appendEvent([
      "type": "pomodoro_started", "minutes": state.minutes, "at": PomodoroStore.nowMs(),
    ])
    await PomodoroNotification.schedule(for: state)
    WidgetCenter.shared.reloadTimelines(ofKind: PomodoroConstants.kind)
    return .result()
  }
}

/// Stop (running) or Reset (done): back to idle.
@available(iOS 17.0, *)
struct StopPomodoroIntent: AppIntent {
  static var title: LocalizedStringResource = "Stop Pomodoro"
  static var isDiscoverable: Bool = false

  init() {}

  func perform() async throws -> some IntentResult {
    PomodoroStore.countFinishedIfNeeded(PomodoroStore.load(), at: Date())
    PomodoroStore.save(nil)
    PomodoroNotification.cancel()
    WidgetCenter.shared.reloadTimelines(ofKind: PomodoroConstants.kind)
    return .result()
  }
}

/// "Pomodoro done": a local notification scheduled by the Start intent for
/// the end (it fires with the app closed), removed by Stop / Reset and by
/// the in-app Stop (AppDelegate's `ro.csm.perseveo/pomodoro` channel).
/// Uses the app's notification permission; without it nothing is shown.
enum PomodoroNotification {
  static func schedule(for state: PomodoroState) async {
    let center = UNUserNotificationCenter.current()
    let content = UNMutableNotificationContent()
    content.title = "Pomodoro done"
    content.body = "\(state.minutes) minutes of focus. Take a short break."
    content.sound = .default
    content.userInfo = ["link": PomodoroConstants.url.absoluteString]
    let seconds = max(1, state.endsAt.timeIntervalSinceNow)
    let request = UNNotificationRequest(
      identifier: PomodoroConstants.notificationId, content: content,
      trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false))
    try? await center.add(request)
  }

  static func cancel() {
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [PomodoroConstants.notificationId])
    center.removeDeliveredNotifications(withIdentifiers: [PomodoroConstants.notificationId])
  }
}

// MARK: - Timeline

struct PomodoroEntry: TimelineEntry {
  let date: Date
  let minutes: Int
  let state: PomodoroState?
  let locked: Bool
}

@available(iOS 17.0, *)
struct PomodoroProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> PomodoroEntry {
    PomodoroEntry(date: Date(), minutes: PomodoroConstants.defaultMinutes, state: nil, locked: false)
  }

  func snapshot(for configuration: PomodoroConfigurationIntent, in context: Context) async
    -> PomodoroEntry
  {
    if context.isPreview {
      return PomodoroEntry(date: Date(), minutes: configuration.minutes, state: nil, locked: false)
    }
    return PomodoroEntry(
      date: Date(), minutes: configuration.minutes, state: PomodoroStore.load(),
      locked: PlusGate.isLocked())
  }

  /// Now, and (while running) the end, where the entry shows "Done". The
  /// app, Start, Stop and Reset reload it; nothing else changes it.
  func timeline(for configuration: PomodoroConfigurationIntent, in context: Context) async
    -> Timeline<PomodoroEntry>
  {
    let now = Date()
    let state = PomodoroStore.load()
    let locked = PlusGate.isLocked()
    var entries = [
      PomodoroEntry(date: now, minutes: configuration.minutes, state: state, locked: locked)
    ]
    // Locked: one static entry; a stored timer is ignored visually.
    if !locked, let state, !state.isDone(at: now) {
      entries.append(
        PomodoroEntry(
          date: state.endsAt, minutes: configuration.minutes, state: state, locked: locked))
    }
    return Timeline(entries: entries, policy: .never)
  }
}

@available(iOS 17.0, *)
struct PomodoroWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: PomodoroConstants.kind, intent: PomodoroConfigurationIntent.self,
      provider: PomodoroProvider()
    ) { entry in
      PomodoroView(entry: entry)
    }
    .configurationDisplayName("Pomodoro")
    .description("A Pomodoro timer you start right on your Home Screen.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

// MARK: - Views

@available(iOS 17.0, *)
struct PomodoroView: View {
  @Environment(\.widgetFamily) private var family
  let entry: PomodoroEntry

  private enum Status { case idle, running(PomodoroState), done }

  private var status: Status {
    // Locked is drawn by LockedTimerView and never gets here.
    guard !entry.locked, let state = entry.state else { return .idle }
    return state.isDone(at: entry.date) ? .done : .running(state)
  }

  private var title: String {
    switch status {
    case .idle: return "Pomodoro"
    case .running(let s): return "Focus · \(s.minutes) min"
    case .done: return "Done"
    }
  }

  var body: some View {
    if entry.locked {
      // Locked never counts and has no Start/Stop: a static sample time
      // beneath the lock line, whatever timer is stored (docs/WIDGETS.md
      // "Plus gate" > "Timer widgets").
      LockedTimerView(
        kind: PlusGate.kindPomodoro, title: "Pomodoro",
        sampleTime: LockedTimerView.sampleTime(minutes: entry.minutes)
      )
      .widgetBackground(WidgetPalette.background)
    } else {
      unlocked
    }
  }

  private var unlocked: some View {
    Group {
      if family == .systemMedium {
        HStack(spacing: 12) {
          RoundedRectangle(cornerRadius: 3).fill(WidgetPalette.brand).frame(width: 6)
          VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            time.font(.system(size: 34, weight: .bold, design: .rounded))
          }
          Spacer(minLength: 4)
          button
        }
      } else {
        VStack(spacing: 6) {
          Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
          time.font(.system(size: 30, weight: .bold, design: .rounded))
          if case .done = status {
            Text("Take a short break.").font(.caption2).foregroundStyle(.secondary)
          }
          button
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .widgetURL(PomodoroConstants.url)
    .widgetBackground(WidgetPalette.background)
  }

  @ViewBuilder
  private var time: some View {
    switch status {
    case .idle:
      Text("\(entry.minutes) min").foregroundStyle(.primary)
    case .running(let s):
      Text(timerInterval: entry.date...s.endsAt, countsDown: true)
        .monospacedDigit()
        .foregroundStyle(WidgetPalette.brand)
    case .done:
      Text("00:00").monospacedDigit().foregroundStyle(WidgetPalette.brand)
    }
  }

  @ViewBuilder
  private var button: some View {
    switch status {
    case .idle:
      Button(intent: StartPomodoroIntent(minutes: entry.minutes)) { label("Start", "play.fill") }
        .buttonStyle(.plain)
    case .running:
      Button(intent: StopPomodoroIntent()) { label("Stop", "stop.fill") }
        .buttonStyle(.plain)
    case .done:
      Button(intent: StopPomodoroIntent()) { label("Reset", "arrow.counterclockwise") }
        .buttonStyle(.plain)
    }
  }

  private func label(_ text: String, _ icon: String) -> some View {
    Label(text, systemImage: icon)
      .font(.subheadline.weight(.semibold))
      .foregroundStyle(.white)
      .padding(.horizontal, 14)
      .padding(.vertical, 7)
      .background(Capsule().fill(WidgetPalette.brand))
  }
}
