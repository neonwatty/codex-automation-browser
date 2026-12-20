import BonsaiKit
import SwiftUI

struct AutomationDetail: View {
  let task: Automation

  var body: some View {
    List {
      Section {
        Text(task.name).font(.headline)
        LabeledContent("Project", value: task.project)
        LabeledContent("Status", value: task.status)
        LabeledContent("Schedule", value: task.schedule)
        if !task.nextRun.isEmpty {
          LabeledContent("Next run", value: task.nextRun)
        }
      }
      if !task.runs.isEmpty {
        Section("Run history") {
          ForEach(task.runs) { run in
            VStack(alignment: .leading, spacing: 5) {
              Text(run.title.isEmpty ? "Recorded run" : run.title)
              Text("\(run.time) · \(run.status)")
                .font(.subheadline).foregroundStyle(.secondary)
            }
          }
        }
      }
    }
    .navigationTitle("Automation")
    .navigationBarTitleDisplayMode(.inline)
  }
}
