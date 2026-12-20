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
