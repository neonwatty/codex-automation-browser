import BonsaiKit
import Foundation
import Testing

@testable import AutomationBrowser

@MainActor
struct OwnerTests {
  private let key = String(repeating: "a", count: 64)

  private func schedule(
    _ id: String, name: String = "Weekly Code Health", status: String = "Scheduled"
  ) -> Automation {
    .init(
      key: id, name: name, project: "River", workflows: ["Audits"],
      nextRun: status == "Scheduled" ? "2027-01-06 11:15" : "", schedule: "Weekly", status: status,
      runs: [
        .init(key: "thread", time: "2026-12-31 09:00", title: "Nothing new", status: "Archived")
      ],
      workflowSource: "Local tags", mode: "Standalone")
  }

  @Test func coverageIsExplicitAndSurfacesDuplicates() {
    let tasks = [
      schedule("one"), schedule("two"), schedule("three", name: "Issue Triage", status: "Paused"),
    ]
    let inventory = Inventory(tasks: tasks, label: "Read", zone: "UTC")
    let entries = CoverageItem.catalog(
      inventory, reports: [],
      scope: [
        "River — Growth & Analytics": .excluded, "River — Dependabot": .gap,
        "River — Issue Triage": .gap,
      ])
    #expect(entries.first { $0.topic == .issues }?.status == .inactive)
    #expect(entries.first { $0.topic == .growth }?.status == .excluded)
    #expect(entries.first { $0.topic == .code }?.matches.count == 2)
    #expect(entries.first { $0.topic == .production }?.status == .unknown)
    #expect(entries.filter(\.canDraft).map(\.topic) == [.dependencies])
  }

  @Test func reportRequiresBothKeysAndPreservesLocalState() throws {
    let inventory = Inventory(
      tasks: [schedule(key)], label: "Read", zone: "UTC", today: "2027-01-01", live: true)
    var mailbox = RunMailbox(reports: [])
    let other = RunRecord(
      taskKey: "another", runKey: "thread", original: nil, inboxSummary: "Different run")
    mailbox.refresh(inventory, records: [other])
    let item = try #require(mailbox.reports.first)
    #expect(item.placement == .unavailable)
    #expect(RunFilter(workflow: "Audits").includes(item))
    #expect(RunFilter(workflow: "Code Health").includes(item))
    #expect(!RunFilter(workflow: "Dependabot").includes(item))
    #expect(item.summary == "Nothing new")
    #expect(item.day.rawValue == "Yesterday")
    mailbox.toggleDetails(item.id)
    mailbox.perform(.flag, on: item.id)
    mailbox.perform(.archive, on: item.id)
    let record = RunRecord(
      taskKey: key, runKey: "thread", original: nil, inboxSummary: "Later reply")
    mailbox.refresh(inventory, records: [record])
    #expect(mailbox.reports.first?.audit.provenance == "Unverified inbox summary")
    #expect(mailbox.reports.first?.unread == false)
    #expect(mailbox.reports.first?.flagged == true)
    #expect(mailbox.reports.first?.archived == true)
    mailbox.refresh(inventory, records: [record, record])
    #expect(mailbox.reports.first?.placement == .unavailable)
  }

  @Test(arguments: [true, false]) func liveSessionAndExpiry(promptExpiry: Bool) async throws {
    let host = (promptExpiry ? "prompt" : "audit") + ".example.org"
    let origin = "https://" + host
    let pref = "publicClient." + origin
    UserDefaults.standard.set("fixture", forKey: pref)
    defer { UserDefaults.standard.removeObject(forKey: pref) }
    var calls = [String]()
    let inventory = Inventory(
      tasks: [schedule(key)], label: "Read", zone: "UTC", today: "2027-01-01", live: true)
    let client = AccessClient(host: host) { request in
      let path = try #require(request.url?.path)
      if path == "/.well-known/oauth-authorization-server" {
        return try JSONSerialization.data(withJSONObject: [
          "authorization_endpoint": origin + "/auth", "token_endpoint": origin + "/token",
          "registration_endpoint": origin + "/register",
        ])
      }
      if path == "/token" { return Data(#"{"access_token":"fixture"}"#.utf8) }
      #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture")
      #expect(request.httpMethod == "GET")
      calls.append(path)
      if path == "/data" { return try JSONEncoder().encode(inventory) }
      if calls.count > 3 { throw Transport.Failure.access }
      if path == "/audit" { throw Transport.Failure.unavailable }
      return Data(#"{"prompt":"Read only"}"#.utf8)
    }
    try await client.authorize { url in
      let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
      let state = try #require(items.first(where: { $0.name == "state" })?.value)
      return try #require(URL(string: AccessClient.callback + "?code=sample&state=" + state))
    }
    let store = BrowserStore(client: client)
    await store.load()
    #expect(calls == ["/data", "/audit"])
    #expect(store.reportNotice != nil)
    #expect(store.mailbox.reports.count == 1)
    #expect(await store.prompt(key) == "Read only")
    #expect(calls.last == "/prompt/" + key)
    if promptExpiry { _ = await store.prompt(key) } else { await store.load() }
    #expect(store.inventory == nil)
    #expect(store.mailbox.reports.isEmpty && store.coverage.isEmpty)
    #expect(store.reportNotice == nil)
  }
}
