import XCTest

final class ScheduleTests: XCTestCase {
  @MainActor
  func testRecordedHistoryAndSearchOnReturn() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--browse-fixture"]
    app.launch()
    let search = app.textFields["directory.search"]
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    search.tap()
    search.typeText("Code Health\n")
    app.buttons["group.Orchard"].tap()
    XCTAssertFalse(app.buttons["automation.2"].exists)
    let schedule = app.buttons["automation.1"]
    XCTAssertTrue(schedule.waitForExistence(timeout: 5))
    schedule.tap()
    let latest = app.staticTexts.containing(
      NSPredicate(format: "label CONTAINS %@", "Review the upload retry policy")
    ).firstMatch
    XCTAssertTrue(latest.waitForExistence(timeout: 5))
    XCTAssertTrue(latest.label.contains("Archived"))
    let earlier = app.staticTexts.containing(
      NSPredicate(format: "label CONTAINS %@", "Check slow tests")
    ).firstMatch
    XCTAssertFalse(earlier.exists)
    let disclosure = app.buttons["history.earlier"]
    if !disclosure.isHittable { app.swipeUp() }
    disclosure.tap()
    XCTAssertTrue(earlier.waitForExistence(timeout: 5))
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(schedule.waitForExistence(timeout: 5))
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(search.waitForExistence(timeout: 5))
    XCTAssertEqual(search.value as? String, "Code Health")
  }
}
