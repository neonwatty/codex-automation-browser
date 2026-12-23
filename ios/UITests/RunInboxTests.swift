import XCTest

final class RunInboxTests: XCTestCase {
  @MainActor
  private func launch(large: Bool = false) -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--runs-fixture"]
    if large {
      app.launchArguments += [
        "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL",
      ]
    }
    app.launch()
    let tab = app.tabBars.buttons["Runs"]
    XCTAssertTrue(tab.waitForExistence(timeout: 10))
    tab.tap()
    return app
  }

  @MainActor
  func testDigestAndHistory() throws {
    let app = launch()
    let items = app.descendants(matching: .any)
    let review = items["run.upload"]
    XCTAssertTrue(review.waitForExistence(timeout: 5))
    XCTAssertTrue(review.label.contains("Review"), review.label)
    XCTAssertTrue(items["run.driver"].label.contains("Decision"))
    try app.performAccessibilityAudit(for: [
      .sufficientElementDescription, .hitRegion, .textClipped,
    ])
    let digest = app.buttons["digest.Today"]
    app.swipeUp()
    XCTAssertTrue(digest.isHittable)
    XCTAssertTrue(digest.label.contains("3 runs"), digest.label)
    XCTAssertTrue(digest.label.contains("2 automations"))
    XCTAssertFalse(items["run.clean"].exists)
    digest.tap()
    XCTAssertTrue(items["run.clean"].waitForExistence(timeout: 5))
    digest.tap()
    let yesterday = app.buttons["day.Yesterday"]
    if !yesterday.isHittable || yesterday.frame.maxY >= app.tabBars.firstMatch.frame.minY {
      app.swipeUp()
    }
    yesterday.tap()
    let missing = items["run.unknown"]
    if !missing.isHittable { app.swipeUp() }
    XCTAssertTrue(missing.label.contains("Summary unavailable"))
  }

  @MainActor
  func testFiltersAndFolders() {
    let app = launch()
    let segments = app.segmentedControls.buttons
    segments["Flagged"].tap()
    let items = app.descendants(matching: .any)
    XCTAssertTrue(items["run.upload"].waitForExistence(timeout: 5))
    XCTAssertFalse(items["run.driver"].exists)
    app.buttons["Filter runs"].tap()
    app.buttons["runs.Project"].tap()
    app.buttons["River"].tap()
    app.buttons["Apply"].tap()
    XCTAssertTrue(app.staticTexts["No matching runs"].waitForExistence(timeout: 5))
    segments["Inbox"].tap()
    XCTAssertTrue(items["run.driver"].waitForExistence(timeout: 5))
    XCTAssertFalse(items["run.upload"].exists)
    app.buttons["runs.clear"].tap()
    XCTAssertTrue(items["run.upload"].waitForExistence(timeout: 5))
    segments["Archive"].tap()
    app.buttons["day.Sun, Dec 20"].tap()
    XCTAssertTrue(items["run.access"].waitForExistence(timeout: 5))
  }

  @MainActor
  func testScheduleMatchesSampleDay() {
    let app = launch()
    app.tabBars.buttons["Projects"].tap()
    app.buttons["group.Juniper"].tap()
    app.buttons["automation.Juniper — Production Health"].tap()
    let next = app.staticTexts.containing(
      NSPredicate(format: "label BEGINSWITH %@", "Next Today")
    ).firstMatch
    XCTAssertTrue(next.waitForExistence(timeout: 5))
  }

  @MainActor
  func testLargeInbox() {
    let app = launch(large: true)
    let row = app.descendants(matching: .any)["run.driver"]
    if !row.isHittable { app.swipeUp() }
    XCTAssertTrue(row.isHittable)
    XCTAssertTrue(row.label.contains("database driver"))
    XCTAssertLessThanOrEqual(row.frame.maxX, app.frame.maxX)
    XCTAssertGreaterThan(row.frame.height, 145)
  }
}
