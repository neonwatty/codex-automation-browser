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
