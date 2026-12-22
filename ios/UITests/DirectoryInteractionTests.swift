import XCTest

final class DirectoryInteractionTests: XCTestCase {
  @MainActor
  func testStatusFilterAndTabIndependence() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--browse-fixture"]
    app.launch()
    let filter = app.buttons["Filter"]
    XCTAssertTrue(filter.waitForExistence(timeout: 10))
    filter.tap()
    app.buttons["filter.Paused"].tap()
    app.buttons["Cancel"].tap()
    XCTAssertTrue(app.buttons["group.River"].exists)
    filter.tap()
    app.buttons["filter.Paused"].tap()
    app.buttons["Apply"].tap()
    XCTAssertTrue(app.buttons["group.Meadow"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["group.River"].exists)
    app.tabBars.buttons["Types"].tap()
    XCTAssertTrue(app.buttons["group.Code Health"].waitForExistence(timeout: 5))
    app.tabBars.buttons["Projects"].tap()
    app.buttons["Clear filter, Paused"].tap()
    XCTAssertTrue(app.buttons["group.River"].waitForExistence(timeout: 5))
  }

  @MainActor
  func testFilterCountsRespectSearch() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--browse-fixture"]
    app.launch()
    let search = app.textFields["directory.search"]
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    search.tap()
    search.typeText("River")
    app.buttons["Filter"].tap()
    let paused = app.buttons["filter.Paused"]
    XCTAssertTrue(paused.waitForExistence(timeout: 5))
    XCTAssertTrue(paused.label.contains("0"), paused.label)
    XCTAssertTrue(app.buttons["filter.No next run"].label.contains("1"))
    XCTAssertTrue(app.buttons["filter.All"].label.contains("2"))
  }
}
