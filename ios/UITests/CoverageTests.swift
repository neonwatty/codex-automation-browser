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
      app.swipeUp(velocity: .slow)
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
  func testMatrixAndReference() {
    let app = launch("Types")
    tap("coverage.open", in: app)
    let gap = "matrix.Orchard — Dependabot"
    tap(gap, in: app)
    XCTAssertTrue(app.buttons["draft.adapt"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["draft.adapt"].isSelected)
    app.swipeUp()
    tap("draft.reference", in: app)
    app.buttons["River"].tap()
    app.buttons["draft.review"].tap()
    let prompt = app.staticTexts["draft.prompt"]
    XCTAssertTrue(prompt.waitForExistence(timeout: 5))
    XCTAssertTrue(prompt.label.contains("For Orchard"))
    XCTAssertTrue(prompt.label.contains("River"))
    let timing = app.descendants(matching: .any)["draft.timing"]
    XCTAssertTrue(timing.label.contains("10:00"), timing.label)
    let authority = app.descendants(matching: .any)["draft.authority"]
    XCTAssertTrue(authority.label.contains("Report only"), authority.label)
    XCTAssertFalse(app.buttons["Send to Codex"].exists)
  }

  @MainActor
  func testProjectFreshDraft() {
    let app = launch("Projects")
    tap("group.Orchard", in: app)
    tap("coverage.open", in: app)
    XCTAssertTrue(app.staticTexts["Orchard coverage"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["coverage.layout"].exists)
    tap("coverage.Orchard — Dependabot", in: app)
    tap("draft.fresh", in: app)
    XCTAssertFalse(app.buttons["draft.reference"].exists)
    app.buttons["draft.review"].tap()
    XCTAssertTrue(app.staticTexts["draft.prompt"].waitForExistence(timeout: 5))
    let basis = app.descendants(matching: .any)["draft.basis"]
    XCTAssertTrue(basis.label.contains("New prompt"), basis.label)
    XCTAssertFalse(app.staticTexts["draft.prompt"].label.contains("Juniper"))
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(app.buttons["draft.fresh"].isSelected)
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
    tap("coverage.Meadow — First exports", in: app)
    XCTAssertTrue(app.staticTexts["First exports"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["draft.adapt"].exists)
  }

  @MainActor
  func testUnavailablePromptUsesOnlyFreshDraft() {
    let app = launch("Projects")
    tap("group.Orchard", in: app)
    tap("coverage.open", in: app)
    tap("coverage.Orchard — Production Health", in: app)
    XCTAssertTrue(app.buttons["draft.fresh"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["draft.adapt"].exists)
    app.buttons["draft.review"].tap()
    let prompt = app.staticTexts["draft.prompt"]
    XCTAssertTrue(prompt.waitForExistence(timeout: 5))
    XCTAssertTrue(prompt.label.contains("Sentry"))
    XCTAssertTrue(prompt.label.contains("Report only"))
  }

  @MainActor
  func testLongNotePreservesInputUntilCorrected() {
    let app = launch("Projects")
    tap("group.Orchard", in: app)
    tap("coverage.open", in: app)
    tap("coverage.Orchard — Production Health", in: app)
    app.swipeUp()
    let note = app.descendants(matching: .any)["draft.note"]
    note.tap()
    let text = String(repeating: "Sample ", count: 34) + "End"
    note.typeText(text)
    let review = app.buttons["draft.review"]
    XCTAssertTrue(app.descendants(matching: .any)["draft.overLimit"].waitForExistence(timeout: 5))
    XCTAssertFalse(review.exists)
    XCTAssertEqual(note.value as? String, text)
    note.typeText(XCUIKeyboardKey.delete.rawValue)
    XCTAssertTrue(review.waitForExistence(timeout: 5))
    review.tap()
    app.swipeUp()
    let reviewed = app.staticTexts["draft.reviewedNote"]
    XCTAssertTrue(reviewed.waitForExistence(timeout: 5))
    XCTAssertEqual(reviewed.label, String(text.dropLast()))
  }

  @MainActor
  func testSuggestionFromRun() {
    let app = launch("Runs")
    tap("run.visits", in: app)
    tap("suggestion.visits", in: app)
    XCTAssertTrue(app.staticTexts["First exports"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["2026-12-22 08:02 MST"].exists)
    tap("draft.existing", in: app)
    XCTAssertTrue(app.staticTexts["Growth & Analytics"].waitForExistence(timeout: 5))
    app.navigationBars.buttons.firstMatch.tap()
    app.buttons["draft.review"].tap()
    XCTAssertTrue(app.staticTexts["draft.prompt"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["draft.prompt"].label.contains("For Meadow"))
    app.navigationBars.buttons.firstMatch.tap()
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(app.buttons["suggestion.visits"].waitForExistence(timeout: 5))
  }

  @MainActor
  func testOwnerRecoveryAndExpiry() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--owner-recovery-fixture"]
    app.launch()
    let tabs = app.tabBars.buttons
    let run = app.buttons["run.1/a"]
    let unavailable = app.staticTexts["Reports unavailable. Showing run titles only."]
    XCTAssertTrue(tabs["Runs"].waitForExistence(timeout: 10))
    tabs["Runs"].tap()
    XCTAssertTrue(run.waitForExistence(timeout: 5))
    XCTAssertTrue(run.label.contains("Original scheduled report"), run.label)

    tabs["Projects"].tap()
    app.buttons["Refresh"].tap()
    tabs["Runs"].tap()
    XCTAssertTrue(unavailable.waitForExistence(timeout: 5))
    XCTAssertTrue(run.label.contains("Run title only"), run.label)
    XCTAssertTrue(run.label.contains("Review the upload retry policy"), run.label)
    XCTAssertFalse(run.label.contains("Suggested automation"))

    tabs["Projects"].tap()
    app.buttons["Refresh"].tap()
    tabs["Runs"].tap()
    let error = app.staticTexts["Couldn’t update automations. Check the connection and try again."]
    XCTAssertTrue(error.waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Owner read 2"].exists)
    XCTAssertTrue(run.label.contains("Run title only"), run.label)

    tabs["Projects"].tap()
    app.buttons["Refresh"].tap()
    tabs["Runs"].tap()
    XCTAssertTrue(app.staticTexts["Owner read 4"].waitForExistence(timeout: 5))
    XCTAssertFalse(error.exists || unavailable.exists)
    XCTAssertTrue(run.label.contains("Original scheduled report"), run.label)
    tap("run.1/a", in: app)
    tap("suggestion.1/a", in: app)
    tap("draft.review", in: app)
    let prompt = app.staticTexts["draft.prompt"]
    XCTAssertTrue(prompt.waitForExistence(timeout: 5))
    XCTAssertTrue(prompt.label.contains("Check queue latency each week."), prompt.label)
    XCTAssertTrue(prompt.label.contains("Report only"))

    tabs["Projects"].tap()
    app.buttons["Refresh"].tap()
    XCTAssertTrue(app.buttons["Sign in with Cloudflare"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Sign in again to refresh."].exists)
    XCTAssertFalse(tabs["Runs"].exists || run.exists || prompt.exists)
    XCTAssertFalse(app.buttons["group.Orchard"].exists)
  }

  @MainActor
  func testOwnerCoverageScopeAndPrompt() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--owner-fixture"]
    app.launch()
    let types = app.tabBars.buttons["Types"]
    XCTAssertTrue(types.waitForExistence(timeout: 10))
    types.tap()
    tap("coverage.open", in: app)
    tap("matrix.River — Code Health", in: app)
    tap("Mark as needed and review", in: app)
    XCTAssertFalse(app.buttons["draft.review"].exists)
    tap("prompt.review", in: app)
    tap("draft.review", in: app)
    let prompt = app.staticTexts["draft.prompt"]
    XCTAssertTrue(prompt.waitForExistence(timeout: 5))
    XCTAssertTrue(prompt.label.contains("Orchard"))
    XCTAssertFalse(prompt.label.contains("Local fixes allowed"))
    XCTAssertFalse(app.buttons["Send to Codex"].exists)
    app.tabBars.buttons["Runs"].tap()
    tap("run.1/a", in: app)
    tap("suggestion.1/a", in: app)
    XCTAssertTrue(app.staticTexts["Check queue latency each week."].waitForExistence(timeout: 5))
  }
}
