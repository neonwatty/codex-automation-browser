import BonsaiKit
import SwiftUI

struct AutomationList: View {
  let title: String
  let tasks: [Automation]
  let byType: Bool

  var body: some View {
    let groups = Dictionary(grouping: tasks) { byType ? $0.project : $0.status }
    List {
      ForEach(groups.keys.sorted(), id: \.self) { group in
        Section(group) {
          ForEach(groups[group] ?? []) { task in
            NavigationLink(value: task) {
              VStack(alignment: .leading, spacing: 6) {
                Text(byType ? task.name : task.browsingName).font(.headline)
                Text(task.nextRun.isEmpty ? task.status : task.nextRun)
                  .font(.subheadline).foregroundStyle(.secondary)
              }
            }
          }
        }
      }
    }
    .navigationTitle(title)
    .toolbar(.visible, for: .navigationBar)
    .navigationDestination(for: Automation.self) { task in
      AutomationDetail(task: task)
    }
  }
}
