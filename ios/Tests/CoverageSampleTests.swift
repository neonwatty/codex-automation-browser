#if DEBUG && targetEnvironment(simulator)
  import Testing

  @testable import AutomationBrowser

  struct CoverageSampleTests {
    @Test func existingSchedulesAndUncertainScopeNeverBecomeGaps() {
      let entries = CoverageSample.all
      #expect(Set(entries.map(\.id)).count == entries.count)
      #expect(
        Set(entries.compactMap(\.schedule).map(\.key)) == Set(RunSamples.inventory.tasks.map(\.key))
      )
      #expect(entries.count { $0.status == .scheduled } == 7)
      #expect(
        Set(entries.filter { $0.status == .gap }.map(\.id)) == [
          "Juniper — Issue Triage", "Orchard — Dependabot", "Orchard — Production Health",
          "River — Code Health",
        ])
      #expect(entries.contains { $0.status == .excluded })
      #expect(entries.contains { $0.status == .unknown })
    }
  }
#endif
