import SwiftUI

struct GroupRow: View {
  let name: String
  let tasks: [Automation]
  let byType: Bool

  var body: some View {
    let planned = tasks.count(where: { !$0.nextRun.isEmpty })
    let paused = tasks.count(where: { $0.status == "Paused" })
    let missing = tasks.count - planned - paused
    HStack(spacing: 14) {
      Image(systemName: byType ? "tag.fill" : "folder.fill")
        .foregroundStyle(.teal)
        .padding(10)
        .background(.teal.opacity(0.12), in: .rect(cornerRadius: 12))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(name).font(.headline)
        Text("\(planned) scheduled · \(paused) paused")
          .font(.subheadline).foregroundStyle(.secondary)
        if missing > 0 {
          Label("\(missing) without a next run", systemImage: "clock.badge.exclamationmark")
            .font(.caption).foregroundStyle(.orange)
        }
      }
      Spacer()
      Text(tasks.count, format: .number).foregroundStyle(.secondary)
    }
    .padding(.vertical, 5)
    .accessibilityElement(children: .combine)
  }
}
