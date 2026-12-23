import XCTest

final class AccessibilityTests: XCTestCase {
  @MainActor
  func testTypesAndMissingSchedule() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--browse-fixture"]
    app.launch()
    let filter = app.buttons["Filter"]
    XCTAssertTrue(filter.waitForExistence(timeout: 10))
    try audit(app)
    app.tabBars.buttons["Types"].tap()
    filter.tap()
    app.buttons["filter.No next run"].tap()
    app.buttons["Apply"].tap()
    let type = app.buttons["group.Dependabot"]
    XCTAssertTrue(type.waitForExistence(timeout: 5))
    XCTAssertTrue(type.label.contains("without a next run"))
    type.tap()
    let task = app.buttons["automation.5"]
    XCTAssertTrue(task.waitForExistence(timeout: 5))
    XCTAssertTrue(task.label.contains("River"))
    XCTAssertTrue(task.label.contains("Dependabot"))
    task.tap()
    let explanation = app.staticTexts.containing(
      NSPredicate(format: "label CONTAINS %@", "hasn’t reported a next run")
    ).firstMatch
    XCTAssertTrue(explanation.waitForExistence(timeout: 5))
    try audit(app)
  }

  @MainActor
  func testLargeTextSearchAndNavigation() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--browse-fixture", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryAccessibilityXL",
    ]
    app.launch()
    let search = app.textFields["directory.search"]
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    search.tap()
    search.typeText("Orchard\n")
    let project = app.buttons["group.Orchard"]
    if !project.isHittable { app.swipeUp() }
    XCTAssertTrue(project.isHittable)
    XCTAssertTrue(project.label.contains("2 scheduled"))
    XCTAssertTrue(project.label.contains("1 paused"))
    project.tap()
    let task = app.buttons["automation.2"]
    XCTAssertTrue(task.waitForExistence(timeout: 5))
    task.tap()
    let title = app.staticTexts["Daily Issue Triage"]
    XCTAssertTrue(title.waitForExistence(timeout: 5))
    XCTAssertGreaterThan(title.frame.height, 45)
    XCTAssertLessThanOrEqual(title.frame.maxX, app.frame.maxX)
    XCTAssertGreaterThanOrEqual(title.frame.minX, app.frame.minX)
    let next = app.staticTexts.containing(
      NSPredicate(format: "label BEGINSWITH %@ AND label != %@", "Next ", "Next run")
    ).firstMatch
    XCTAssertTrue(next.waitForExistence(timeout: 5))
    XCTAssertGreaterThanOrEqual(next.frame.minY, title.frame.maxY)
    XCTAssertLessThanOrEqual(next.frame.maxX, app.frame.maxX)
    XCTAssertGreaterThanOrEqual(next.frame.minX, app.frame.minX)
  }

  @MainActor
  private func audit(_ app: XCUIApplication) throws {
    try app.performAccessibilityAudit(for: [
      .sufficientElementDescription, .trait, .hitRegion, .textClipped,
    ])
  }
}
