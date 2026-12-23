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

    @Test func undoTargetsOnlyTheLastChangeAcrossFolders() throws {
      var mailbox = RunMailbox(reports: RunSamples.reports)
      mailbox.perform(.flag, on: "driver")
      mailbox.perform(.archive, on: "driver")
      #expect(mailbox.badge == 1)
      mailbox.folder = .flagged
      let saved = try #require(mailbox.visible.first { $0.id == "driver" })
      #expect(saved.archived)
      #expect(saved.unread)
      mailbox.toggleDetails("driver")
      mailbox.undo()
      let restored = try #require(mailbox.visible.first { $0.id == "driver" })
      #expect(mailbox.expandedID == "driver")
      #expect(!restored.archived)
      #expect(!restored.unread)
      #expect(restored.flagged)
      #expect(mailbox.badge == 2)
      #expect(mailbox.lastChange == nil)
      mailbox.undo()
      #expect(mailbox.visible.contains { $0.id == "driver" })
    }

    @Test func undoKeepsNewlyOpenedDetailsOnlyWhenStillVisible() {
      var mailbox = RunMailbox(reports: RunSamples.reports)
      mailbox.perform(.flag, on: "driver")
      mailbox.toggleDetails("driver")
      mailbox.undo()
      #expect(mailbox.expandedID == "driver")
      mailbox.perform(.flag, on: "driver")
      mailbox.folder = .flagged
      mailbox.toggleDetails("driver")
      mailbox.undo()
      #expect(mailbox.expandedID == nil)
    }

    @Test func undoDoesNotReplaceAnotherExpandedRun() {
      var mailbox = RunMailbox(reports: RunSamples.reports)
      mailbox.toggleDetails("upload")
      mailbox.perform(.flag, on: "upload")
      #expect(mailbox.expandedID == nil)
      mailbox.toggleDetails("driver")
      mailbox.undo()
      #expect(mailbox.expandedID == "driver")
      mailbox.filter.project = "Meadow"
      #expect(mailbox.expandedID == nil)
      #expect(mailbox.visible.first?.audit.suggestion != nil)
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
