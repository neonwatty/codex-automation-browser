import BonsaiKit
import SwiftUI

struct GroupRow: View {
  let name: String
  let tasks: [Automation]
  let byType: Bool

  var body: some View {
    let counts = StatusCounts(tasks)
    HStack(spacing: 14) {
      Image(systemName: byType ? "tag.fill" : "folder.fill")
        .foregroundStyle(.teal)
        .padding(10)
        .background(.teal.opacity(0.12), in: .rect(cornerRadius: 12))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(name).font(.headline)
        Text("\(counts.scheduled) scheduled · \(counts.paused) paused")
          .font(.subheadline).foregroundStyle(.secondary)
        if counts.missing > 0 {
          Label("\(counts.missing) without a next run", systemImage: "clock.badge.exclamationmark")
            .font(.caption).foregroundStyle(.orange)
        }
      }
      Spacer()
      Text(counts.total, format: .number).foregroundStyle(.secondary)
    }
    .padding(.vertical, 5)
    .accessibilityElement(children: .combine)
  }
}
