import BonsaiKit
import Foundation
import Testing

@Test func mobileContractAndDirectory() throws {
  let json = """
    {"label":"Read","zone":"UTC","tasks":[
      {"key":"1","name":"A","project":"River","workflows":["PR","CI"],
       "nextRun":"2026-01-01 12:00","schedule":"Daily","status":"Scheduled","runs":[]},
      {"key":"2","name":"B","project":"Alpha","workflows":["CI"],
       "nextRun":"","schedule":"Daily","status":"Paused","runs":[]}
    ]}
    """
  let view = try JSONDecoder().decode(Inventory.self, from: Data(json.utf8))
  #expect(try JSONDecoder().decode(Inventory.self, from: JSONEncoder().encode(view)) == view)
  #expect(view.groups(byType: true)["CI"]?.count == 2)
  let counts = StatusCounts(view.tasks)
  #expect(counts.scheduled == 1 && counts.paused == 1 && counts.missing == 0)
  let projects = view.groups(byType: false)
  #expect(Inventory.names(in: projects, matching: "") == ["River", "Alpha"])
  #expect(Inventory.names(in: projects, matching: "Ph") == ["Alpha"])
}

@Test func pausedAndMissingTimesAreDisjoint() throws {
  let json = """
    {"label":"Read","tasks":[
      {"key":"a","name":"A","project":"River","workflows":["CI"],
       "nextRun":"stale","schedule":"Daily","status":"Paused","runs":[]},
      {"key":"b","name":"B","project":"Alpha","workflows":["CI"],
       "nextRun":"","schedule":"Once","status":"No next run","runs":[]}
    ]}
    """
  let view = try JSONDecoder().decode(Inventory.self, from: Data(json.utf8))
  let counts = StatusCounts(view.tasks)
  #expect(counts.total == 2 && counts.scheduled == 0)
  #expect(counts.paused == 1 && counts.missing == 1)
  #expect(Inventory.names(in: view.groups(byType: false), matching: "") == ["Alpha", "River"])
}

@Test func simpleRules() {
  let weekly = "DTSTART:20260603\r\nRRULE:FREQ=WEEKLY;BYDAY=MO,FR;BYHOUR=7,20;BYMINUTE=5;BYSECOND=0"
  #expect(Schedule.describe(weekly).label == "Mon, Fri · 07:05, 20:05")
  #expect(Schedule.describe("FREQ=HOURLY").label == "Every hour")
  #expect(Schedule.describe("FREQ=MONTHLY;INTERVAL=3").label == "Every 3 months")
  #expect(Schedule.describe("FREQ=YEARLY;COUNT=1").frequency == "One-time")
  for rule in [
    "", "FREQ=DAILY;BYDAY=WE", "FREQ=YEARLY;BYHOUR=24;BYMINUTE=0",
    "FREQ=DAILY;INTERVAL=0", "FREQ=WEEKLY;BYDAY=QQ", "FREQ=DAILY;UNTIL=20260101",
  ] {
    #expect(Schedule.describe(rule).frequency == "Custom")
  }
}

@Test func grouping() {
  var labels = Labels()
  labels.aliases = ["demo": "Garden"]
  #expect(labels.group(paths: ["/hidden/demo/"], threadFolder: nil).repo.isEmpty)
  #expect(labels.group(paths: [], threadFolder: "/hidden/demo").project == "Garden")
  #expect(labels.group(paths: ["a", "b"], threadFolder: nil).project == "Multiple folders")
  #expect(Labels.workflows("PRs and Sentry Issues") == ["Sentry", "Issues", "PR & CI"])
  #expect(Labels.workflows("printer") == ["Other"])
  #expect(Labels.workflows("CI检查 自动PR 检查SEO") == ["PR & CI", "SEO"])
  #expect(Labels.workflows("PR2 _SEO") == ["Other"])
}

@Test func browsingPreservesOverridesAndWireValues() {
  func item(_ key: String, _ name: String, _ next: String, tags: [String]? = nil) -> Automation {
    Automation(
      key: key, name: name, project: "Orchard", workflows: tags ?? Labels.workflows(name),
      nextRun: next, schedule: "Daily", status: "Scheduled", runs: [],
      workflowSource: tags == nil ? "Task name" : "Local tags")
  }
  let triage = item("1", "Orchard — Daily Issue Triage", "2026-12-22 09:00")
  let audit = item("2", "Weekly Code Health", "2026-12-22 08:00")
  let custom = item("3", "Code Health", "", tags: ["Mine", "Mine", "Review"])
  let inventory = Inventory(tasks: [triage, audit, custom], label: "Sample", zone: "UTC")
  let projects = inventory.groups(byType: false, query: "  orchard ", state: .scheduled)
  #expect(projects["Orchard"]?.map(\.key) == ["2", "1"])
  #expect(inventory.groups(byType: false, query: "TRIAGE", state: nil)["Orchard"] == [triage])
  #expect(triage.browsingName == "Daily Issue Triage")
  #expect(triage.workflows == ["Issues"])
  let mixed = item("7", "Sentry Issue Triage and Dependabot", "")
  #expect(Set(mixed.browsingTypes) == ["Sentry", "Issue Triage", "Dependabot"])
  let followUp = Automation(
    key: "8", name: "Check Sentry", project: "River", workflows: ["Sentry", "Monitoring"],
    nextRun: "", schedule: "Hourly", status: "Scheduled", runs: [],
    workflowSource: "Task name", mode: "Follow-up")
  #expect(Set(followUp.browsingTypes) == ["Sentry", "Monitoring", "Follow-ups"])
  let types = inventory.groups(byType: true, query: "", state: nil)
  #expect(types["Mine"] == [custom] && types["Review"] == [custom])
  #expect(types["Issue Triage"] == [triage] && types["Code Health"] == [audit])
  #expect(inventory.groups(byType: true, query: "Mine", state: .missing).count == 1)
  #expect(item("4", "Monthly Growth & Analytics", "").browsingTypes == ["Growth & Analytics"])
  #expect(item("5", "Dependabot Maintenance", "").browsingTypes == ["Dependabot"])
  #expect(item("6", "Other", "", tags: []).browsingTypes == ["Other"])
}
