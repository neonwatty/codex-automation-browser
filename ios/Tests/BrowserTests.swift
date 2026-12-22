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
}

@Test func relativeDaysUseTheOriginZone() throws {
  let now = try #require(ISO8601DateFormatter().date(from: "2026-12-23T02:00:00Z"))
  let stamp = "2026-12-23 09:00"
  #expect(ScheduleTime.display(stamp, zone: "America/Phoenix", now: now).hasPrefix("Tomorrow"))
  #expect(ScheduleTime.display(stamp, zone: "UTC", now: now).hasPrefix("Today"))
  #expect(ScheduleTime.display(stamp, zone: nil, now: now) == stamp)
  #expect(ScheduleTime.display("unknown", zone: "UTC", now: now) == "unknown")
}
