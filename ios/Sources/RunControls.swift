#if DEBUG && targetEnvironment(simulator)
  import SwiftUI

  struct RunFolderPicker: View {
    @Environment(\.dynamicTypeSize) private var size
    @Binding var selection: RunMailbox.Folder

    var body: some View {
      if size.isAccessibilitySize {
        picker.pickerStyle(.menu).controlSize(.large)
      } else {
        picker.pickerStyle(.segmented)
      }
    }

    private var picker: some View {
      Picker("Run mailbox", selection: $selection) {
        ForEach(RunMailbox.Folder.allCases, id: \.self) { folder in
          Text(folder.rawValue).tag(folder)
        }
      }
    }
  }

  struct RunFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var mailbox: RunMailbox
    @State var draft: RunFilter

    var body: some View {
      NavigationStack {
        Form {
          choice("Project", Set(mailbox.reports.map(\.schedule.project)), $draft.project)
          choice("Workflow", Set(mailbox.reports.map(\.schedule.workflow)), $draft.workflow)
          Picker("Date", selection: $draft.period) {
            ForEach(RunFilter.Period.allCases, id: \.self) { period in
              Text(period.rawValue).tag(period)
            }
          }
          Button("Clear filters") { draft = RunFilter() }
            .disabled(draft == RunFilter())
        }
        .navigationTitle("Filter runs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("Apply") {
              mailbox.filter = draft
              dismiss()
            }
          }
        }
      }
      .presentationDetents([.medium, .large])
    }

    private func choice(
      _ title: String, _ values: Set<String>, _ selection: Binding<String?>
    ) -> some View {
      Picker(title, selection: selection) {
        Text("All").tag(nil as String?)
        ForEach(values.sorted(), id: \.self) { value in Text(value).tag(Optional(value)) }
      }
      .accessibilityIdentifier("runs." + title)
    }
  }
#endif
