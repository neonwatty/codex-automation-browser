import BonsaiKit
import SwiftUI

struct AutomationDetail: View {
  @Environment(BrowserStore.self) private var store
  let task: Automation
  let zone: String?

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: 9) {
          Label(task.project, systemImage: "folder").font(.subheadline).foregroundStyle(.secondary)
          Text(task.browsingName)
            .font(.system(.title, design: .serif, weight: .bold))
            .accessibilityAddTraits(.isHeader)
          Label {
            if task.scheduleState == .scheduled {
              NextRun(stamp: task.nextRun, zone: zone, includeLabel: true)
            } else {
              Text(task.scheduleState.rawValue)
            }
          } icon: {
            Image(systemName: task.scheduleState.symbol).foregroundStyle(task.scheduleState.tint)
          }
          .font(.headline)
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
      }
      Section {
        LabeledContent("Status", value: task.scheduleState.rawValue)
        if task.scheduleState == .scheduled {
          LabeledContent("Next run", value: task.nextRun)
        }
        LabeledContent("Schedule", value: task.schedule)
        if let zone, !zone.isEmpty {
          LabeledContent("Time zone", value: zone)
        }
      } footer: {
        if task.scheduleState == .missing {
          Text(
            "This automation is active, but Codex hasn’t reported a next run. Check its schedule on your Mac."
          )
        }
      }
      if store.showsReports {
        Section(store.sample ? "Sample instructions" : "Current instructions") {
          SchedulePrompt(schedule: RunSchedule(task)).id(task.key).id(store.updatedAt)
        }
      }
      history
      Section {
        DisclosureGroup("Details") {
          LabeledContent("Types", value: task.browsingTypes.joined(separator: ", "))
          if let mode = task.mode { LabeledContent("Mode", value: mode) }
          if let model = task.model, !model.isEmpty { LabeledContent("Model", value: model) }
        }
      }
    }
    .listSectionSpacing(16)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.visible, for: .navigationBar)
  }

  private var history: some View {
    Section("Latest recorded run") {
      if let latest = task.runs.first {
        runRow(latest)
        if task.runs.count > 1 {
          DisclosureGroup("Earlier runs (\(task.runs.count - 1))") {
            ForEach(task.runs.dropFirst()) { run in runRow(run) }
          }
          .accessibilityIdentifier("history.earlier")
        }
      } else if let time = task.lastRun, !time.isEmpty {
        LabeledContent("Last run", value: time)
        Text("Individual run details are unavailable.").foregroundStyle(.secondary)
      } else {
        Text("No recorded runs yet.").foregroundStyle(.secondary)
      }
    }
  }

  private func runRow(_ run: Automation.Run) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(run.title.isEmpty ? "Recorded run" : run.title).font(.headline)
      Text([run.time, run.status].filter { !$0.isEmpty }.joined(separator: " · "))
        .font(.subheadline).foregroundStyle(.secondary)
    }
    .padding(.vertical, 4)
    .accessibilityElement(children: .combine)
  }
}
