import Foundation
import Testing

@testable import AutomationBrowser

@MainActor
struct BrowserTests {
  @Test func validatesCallback() throws {
    let prefix = AccessClient.callback
    let valid = try #require(URL(string: prefix + "?state=abc&code=test"))
    #expect(try AccessClient.callbackCode(valid, state: "abc") == "test")
    for suffix in [
      "?state=bad&code=test", "?state=abc&error=denied", "?state=abc&code=a&code=b",
      "/other?state=abc&code=test",
    ] {
      let invalid = try #require(URL(string: prefix + suffix))
      #expect(throws: Transport.Failure.self) {
        try AccessClient.callbackCode(invalid, state: "abc")
      }
    }
  }

  @Test func groupsByTypeAndProject() {
    let item = Automation(
      key: "1", name: "Check", project: "Orchard", workflows: ["PR", "CI"],
      nextRun: "", schedule: "Weekly", status: "Paused", runs: [])
    let model = Inventory(tasks: [item], label: "Sample", zone: "UTC")
    #expect(model.groups(byType: true).count == 2)
    #expect(model.groups(byType: false)["Orchard"] == [item])
  }
}
