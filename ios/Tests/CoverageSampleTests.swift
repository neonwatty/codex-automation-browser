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
      #expect(entries.count { $0.status == .suggested } == 1)
      #expect(entries.contains { $0.status == .excluded })
      #expect(entries.contains { $0.status == .unknown })
      for entry in entries where entry.canDraft {
        #expect(entry.schedule == nil)
        #expect(entry.status != .excluded)
        #expect(entry.status != .unknown)
      }
    }

    @Test func suggestionIsTraceableToItsSpecificRun() throws {
      let run = try #require(RunSamples.reports.first { $0.id == "visits" })
      let entry = try #require(CoverageSample.suggestion(for: run))
      #expect(entry.id == "Meadow — First exports")
      #expect(entry.source?.id == run.id)
      #expect(entry.source?.audit.evidence == run.audit.evidence)
      #expect(entry.references.isEmpty)
      #expect(RunSamples.reports.compactMap { CoverageSample.suggestion(for: $0) } == [entry])
    }

    @Test func requestUsesTimingAndLeavesAuthorityBehind() {
      let target = CoverageSample(project: "Orchard", topic: .dependencies)
      #expect(target.references.map(\.project) == ["Juniper", "River"])
      for source in target.references {
        let request = SampleRequest(target: target, reference: source, note: "")
        #expect(request.cadence == source.cadence)
        #expect(request.prompt.contains(source.project))
        #expect(request.prompt.contains("For Orchard"))
        #expect(request.prompt.contains("Report only"))
        #expect(!request.prompt.contains("Merge only compatible"))
      }
      let triage = CoverageSample(project: "Juniper", topic: .issues)
      #expect(triage.references.count == 2)
      for source in triage.references {
        let request = SampleRequest(target: triage, reference: source, note: "")
        #expect(source.sampleAuthority == "Local fixes")
        #expect(request.prompt.contains("Report only"))
        #expect(!request.prompt.contains("Fix locally"))
      }
      let fresh = SampleRequest(target: target, reference: nil, note: "")
      #expect(fresh.cadence == "Tue · 10:00")
      #expect(!fresh.prompt.contains("Juniper"))
      let production = CoverageSample(project: "Orchard", topic: .production)
      #expect(production.references.isEmpty)
      #expect(production.canDraft)
    }
  }
#endif
