import XCTest

final class RefreshTests: XCTestCase {
  @MainActor
  func testBonsaiSignInFitsLandscape() {
    let app = XCUIApplication()
    app.launch()
    let signIn = app.buttons["Sign in with Cloudflare"]
    XCTAssertTrue(signIn.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Bonsai"].exists)
    let orientation = XCUIDevice.shared.orientation
    defer { XCUIDevice.shared.orientation = orientation }
    XCUIDevice.shared.orientation = .landscapeLeft
    if !signIn.isHittable { app.swipeUp() }
    XCTAssertTrue(signIn.isHittable)
  }

  @MainActor
  func testPullOnBothDirectories() throws {
    let app = XCUIApplication()
    app.launchArguments = ["--refresh-fixture"]
    app.launch()
    continueAfterFailure = false
    let directory = app.collectionViews.firstMatch
    XCTAssertTrue(directory.waitForExistence(timeout: 10))
    XCTAssertFalse(app.tabBars.buttons["Runs"].exists)
    let status = app.descendants(matching: .any)["inventory.status"]
    XCTAssertTrue(status.waitForExistence(timeout: 5))
    XCTAssertTrue(status.label.contains("Updated"))
    for (index, tab) in ["Projects", "Types"].enumerated() {
      app.tabBars.buttons[tab].tap()
      XCTAssertFalse(app.buttons["coverage.open"].exists)
      XCTAssertTrue(app.staticTexts["Read \(2 * index + 1)"].waitForExistence(timeout: 5))
      let start = directory.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.36))
      let end = directory.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.88))
      start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
      XCTAssertTrue(app.staticTexts["Read \(2 * index + 2)"].waitForExistence(timeout: 5))
      app.buttons["Refresh"].tap()
      XCTAssertTrue(app.staticTexts["Read \(2 * index + 3)"].waitForExistence(timeout: 5))
    }
  }
}
