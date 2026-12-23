import BonsaiKit
import SwiftUI

struct AutomationList: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var transition
  let title: String
  let tasks: [Automation]
  let byType: Bool
  let zone: String?

  private struct Destination: Hashable {
    let key: String
  }

  var body: some View {
    let groups = Dictionary(grouping: tasks, by: \.scheduleState)
    List {
      Section {
        Text(title)
          .font(.system(.largeTitle, design: .serif, weight: .bold))
          .accessibilityAddTraits(.isHeader)
          .listRowBackground(Color.clear)
          .listRowInsets(EdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 6))
      }
      #if DEBUG && targetEnvironment(simulator)
        CoverageLink(project: byType ? nil : title)
      #endif
      ForEach(ScheduleState.allCases, id: \.self) { state in
        if let items = groups[state] {
          Section(state.rawValue) {
            ForEach(items) { task in
              NavigationLink(value: Destination(key: task.key)) {
                row(task)
              }
              .accessibilityIdentifier("automation." + task.key)
              .matchedTransitionSource(id: task.key, in: transition)
            }
          }
        }
      }
    }
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.visible, for: .navigationBar)
    .navigationDestination(for: Destination.self) { destination in
      if let task = tasks.first(where: { $0.key == destination.key }) {
        let detail = AutomationDetail(task: task, zone: zone)
        if reduceMotion {
          detail
        } else {
          detail.navigationTransition(.zoom(sourceID: task.key, in: transition))
        }
      } else {
        ContentUnavailableView(
          "Automation unavailable", systemImage: "calendar.badge.exclamationmark")
      }
    }
  }

  private func row(_ task: Automation) -> some View {
    HStack(alignment: .top, spacing: 12) {
      Image(systemName: task.scheduleState.symbol)
        .foregroundStyle(task.scheduleState.tint)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 5) {
        Text(byType ? task.project : task.browsingName).font(.headline)
        if byType { Text(task.browsingName).font(.subheadline) }
        Group {
          if task.scheduleState == .scheduled {
            NextRun(stamp: task.nextRun, zone: zone)
          } else {
            Text(task.schedule)
          }
        }
        .font(.subheadline).foregroundStyle(.secondary)
      }
    }
    .padding(.vertical, 5)
    .accessibilityElement(children: .combine)
  }
}

extension ScheduleState {
  var symbol: String {
    switch self {
    case .scheduled: "clock.fill"
    case .paused: "pause.circle.fill"
    case .missing: "exclamationmark.circle.fill"
    }
  }

  var tint: Color {
    switch self {
    case .scheduled: .teal
    case .paused: .secondary
    case .missing: .orange
    }
  }
}

struct NextRun: View {
  let stamp: String
  let zone: String?
  var includeLabel = false

  private func referenceDate(_ now: Date) -> Date {
    #if DEBUG && targetEnvironment(simulator)
      if ProcessInfo.processInfo.arguments.contains(RunSamples.argument) {
        return RunSamples.referenceDate ?? now
      }
    #endif
    return now
  }

  var body: some View {
    TimelineView(.periodic(from: .now, by: 60)) { context in
      let time = ScheduleTime.display(stamp, zone: zone, now: referenceDate(context.date))
      if includeLabel {
        Text("Next \(time)")
      } else {
        Text(time)
      }
    }
  }
}

enum ScheduleTime {
  static func display(_ stamp: String, zone: String?, now: Date = .now) -> String {
    guard let zone, let timeZone = TimeZone(identifier: zone) else { return stamp }
    let parser = DateFormatter()
    parser.locale = Locale(identifier: "en_US_POSIX")
    parser.timeZone = timeZone
    parser.dateFormat = "yyyy-MM-dd HH:mm"
    guard let date = parser.date(from: stamp), parser.string(from: date) == stamp else {
      return stamp
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let delta = calendar.dateComponents(
      [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)
    ).day
    let clock = Date.FormatStyle(date: .omitted, time: .shortened, timeZone: timeZone)
    switch delta {
    case 0: return "Today · " + date.formatted(clock)
    case 1: return "Tomorrow · " + date.formatted(clock)
    case -1: return "Yesterday · " + date.formatted(clock)
    default:
      return date.formatted(
        Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: timeZone))
    }
  }
}
