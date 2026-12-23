#if DEBUG && targetEnvironment(simulator)
  import Testing

  @testable import AutomationBrowser

  struct RunMailboxTests {
    @Test func attentionIsUniqueAndFiltersLeaveTheTabBadgeAlone() {
      var mailbox = RunMailbox(reports: RunSamples.reports)
      #expect(mailbox.badge == 2)
      #expect(mailbox.attention.map(\.id) == ["driver", "upload"])
      let listed = mailbox.attention + RunReport.Day.allCases.flatMap { mailbox.entries(on: $0) }
      #expect(listed.map(\.id).sorted() == mailbox.visible.map(\.id).sorted())
      mailbox.filter = RunFilter(project: "River", workflow: "Issue Triage", period: .recent)
      #expect(mailbox.visible.map(\.id) == ["clean", "empty"])
      #expect(mailbox.attention.isEmpty)
      #expect(mailbox.badge == 2)
      mailbox.filter.period = .today
      #expect(mailbox.visible.map(\.id) == ["clean"])
      mailbox.folder = .archive
      #expect(mailbox.visible.isEmpty)
    }

    @Test func sampleSchedulesContainTheirOwnRunsInOrder() {
      let inventory = RunSamples.inventory
      let samples = RunSamples.reports
      #expect(Set(samples.map(\.id)).count == samples.count)
      #expect(inventory.tasks.flatMap(\.runs).count == samples.count)
      for task in inventory.tasks {
        let expected = samples.filter { $0.schedule.key == task.key }
          .sorted { $0.timestamp > $1.timestamp }
        #expect(!expected.isEmpty)
        #expect(task.runs.map(\.key) == expected.map(\.id))
      }
    }
  }
#endif
