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
