#if DEBUG && targetEnvironment(simulator)
  import SwiftUI

  struct RunSummary: View {
    @Environment(\.dynamicTypeSize) private var size
    let run: RunReport
    let showDay: Bool

    private var icon: (symbol: String, tint: Color) {
      switch run.placement {
      case .attention(.decision): ("arrow.triangle.branch", .orange)
      case .attention(.review): ("doc.text.magnifyingglass", .orange)
      case .attention(.investigate): ("magnifyingglass", .orange)
      case .attention(.interrupted): ("exclamationmark.triangle.fill", .red)
      case .unavailable: ("questionmark.circle", .gray)
      case .report: ("chart.bar.fill", .teal)
      case .digest: ("checkmark", .teal)
      }
    }

    private var subtitle: String {
      switch run.placement {
      case .attention(let reason): run.schedule.workflow + " · " + reason.rawValue
      case .unavailable: run.schedule.workflow + " · Summary unavailable"
      case .report, .digest: run.schedule.workflow
      }
    }

    var body: some View {
      HStack(alignment: .top, spacing: 10) {
        if !size.isAccessibilitySize {
          Image(systemName: icon.symbol)
            .foregroundStyle(icon.tint)
            .font(.subheadline.weight(.semibold))
            .frame(width: 32, height: 32)
            .background(icon.tint.opacity(0.13), in: .rect(cornerRadius: 10))
            .accessibilityHidden(true)
        }
        VStack(alignment: .leading, spacing: 4) {
          ViewThatFits(in: .horizontal) {
            HStack {
              project.fixedSize()
              Spacer()
              time.fixedSize()
            }
            VStack(alignment: .leading) {
              project
              time
            }
          }
          Text(subtitle).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
          Text(run.summary).font(.subheadline)
          if run.audit.suggestion != nil {
            Label("Suggested automation", systemImage: "lightbulb")
              .font(.caption.weight(.medium)).foregroundStyle(.tint)
          }
          if run.archived {
            Label("Archived", systemImage: "archivebox").font(.caption).foregroundStyle(.secondary)
          }
        }
      }
      .padding(.vertical, 5)
      .accessibilityElement(children: .combine)
    }

    private var project: some View {
      HStack(spacing: 6) {
        if run.unread {
          Image(systemName: "circle.fill").font(.caption2).foregroundStyle(.blue)
            .accessibilityLabel("Unread")
        }
        Text(run.schedule.project).font(.headline)
        if run.flagged {
          Image(systemName: "flag.fill").font(.caption).foregroundStyle(.orange)
            .accessibilityLabel("Flagged")
        }
      }
    }

    private var time: some View {
      Text(showDay && run.day != .today ? run.day.rawValue : run.clock)
        .font(.caption).foregroundStyle(.secondary)
    }
  }
#endif
