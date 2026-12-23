import XCTest

final class CoverageTests: XCTestCase {
  @MainActor
  private func launch(_ tab: String, large: Bool = false) -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--runs-fixture"]
    if large {
      app.launchArguments += [
        "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL",
      ]
    }
    app.launch()
    let destination = app.tabBars.buttons[tab]
    XCTAssertTrue(destination.waitForExistence(timeout: 10))
    destination.tap()
    return app
  }

  @MainActor
  private func tap(_ id: String, in app: XCUIApplication) {
    let button = app.buttons[id]
    for _ in 0..<5 {
      if button.isHittable && button.frame.midY < app.tabBars.firstMatch.frame.minY {
        button.tap()
        return
      }
      app.swipeUp()
    }
    XCTFail("Button unavailable: " + id)
  }

  @MainActor
  func testMatrixAndScope() throws {
    let app = launch("Types")
    tap("coverage.open", in: app)
    let gap = "matrix.Orchard — Dependabot"
    XCTAssertTrue(app.buttons[gap].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons[gap].label.contains("Gap"))
    try app.performAccessibilityAudit(for: [.textClipped, .hitRegion])
    tap("matrix.Juniper — Growth & Analytics", in: app)
    XCTAssertTrue(app.staticTexts["Excluded"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["draft.review"].exists)
    app.navigationBars.buttons.firstMatch.tap()
    tap("matrix.Meadow — Code Health", in: app)
    XCTAssertTrue(app.staticTexts["Unknown"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["draft.review"].exists)
  }

  @MainActor
  func testProjectCoverage() {
    let app = launch("Projects")
    tap("group.Orchard", in: app)
    tap("coverage.open", in: app)
    XCTAssertTrue(app.staticTexts["Orchard coverage"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["coverage.layout"].exists)
    tap("coverage.Orchard — Dependabot", in: app)
    XCTAssertTrue(app.staticTexts["Gap"].waitForExistence(timeout: 5))
  }

  @MainActor
  func testListAndScheduledDestination() {
    let app = launch("Types")
    tap("coverage.open", in: app)
    tap("coverage.layout", in: app)
    XCTAssertFalse(app.buttons["matrix.Orchard — Dependabot"].exists)
    tap("coverage.Juniper — Dependabot", in: app)
    tap("prompt.review", in: app)
    let predicate = NSPredicate(format: "label CONTAINS %@", "Merge only compatible")
    XCTAssertTrue(app.staticTexts.containing(predicate).firstMatch.waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["draft.review"].exists)
  }

  @MainActor
  func testLargeCoverageUsesList() {
    let app = launch("Types", large: true)
    tap("coverage.open", in: app)
    XCTAssertFalse(app.buttons["coverage.layout"].exists)
    tap("coverage.Juniper — Issue Triage", in: app)
    XCTAssertTrue(app.staticTexts["Gap"].waitForExistence(timeout: 5))
  }
}
