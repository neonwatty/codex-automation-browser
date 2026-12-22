import BonsaiKit
import SwiftUI

struct GroupRow: View {
  let name: String
  let tasks: [Automation]
  let byType: Bool

  private var icon: (String, Color) {
    guard byType else { return ("folder.fill", .teal) }
    switch name {
    case "Issue Triage": return ("checklist", .teal)
    case "Code Health": return ("stethoscope", .indigo)
    case "Dependabot": return ("shippingbox.fill", .orange)
    case "Growth & Analytics", "Product Analytics": return ("chart.bar.fill", .blue)
    case "Production Health": return ("shield.fill", .purple)
    case "Follow-ups": return ("clock.fill", .indigo)
    default: return ("tag.fill", .teal)
    }
  }

  var body: some View {
    let counts = StatusCounts(tasks)
    HStack(spacing: 12) {
      Image(systemName: icon.0)
        .foregroundStyle(icon.1)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(width: 38, height: 38)
        .background(icon.1.opacity(0.13), in: .rect(cornerRadius: 11))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(name).font(.headline)
        if counts.scheduled + counts.paused > 0 {
          Text(
            [
              counts.scheduled > 0 ? "\(counts.scheduled) scheduled" : nil,
              counts.paused > 0 ? "\(counts.paused) paused" : nil,
            ]
            .compactMap { $0 }.joined(separator: " · ")
          )
          .font(.subheadline).foregroundStyle(.secondary)
        }
        if counts.missing > 0 {
          Text("\(counts.missing) without a next run")
            .font(.subheadline)
        }
      }
    }
    .padding(.vertical, 5)
    .accessibilityElement(children: .combine)
  }
}
