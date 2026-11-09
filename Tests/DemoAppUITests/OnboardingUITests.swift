//
//  OnboardingUITests.swift
//

import XCTest

// MARK: - OnboardingUITests

/// The completion contract of a top-level child flow. Skip only pops the entry screen, so the coordinator cancels
/// itself and its parent gets no result; Get started finishes the flow, and the parent pops the screen and reports
/// the result with a snackbar. The snackbar is what tells the two paths apart.
final class OnboardingUITests: UITestCase {

    private var resultSnackbar: XCUIElement { app.staticTexts["Onboarding finished"] }

    override func setUp() {
        super.setUp()
        openModule("Onboarding", until: app.navigationBars.buttons["Skip"])
    }

    func test_skip_returnsHomeWithoutAResult() {
        app.navigationBars.buttons["Skip"].tap()

        XCTAssertTrue(app.navigationBars[Self.homeNavTitle].waitForExistence(timeout: uiTimeout), "Skip should return home")
        XCTAssertFalse(resultSnackbar.waitForExistence(timeout: 2), "an abandoned flow reports no result")
    }

    func test_begin_returnsHomeAndReportsTheResult() {
        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: uiTimeout))
        next.tap()
        next.tap()
        let begin = app.buttons["Get started"]
        XCTAssertTrue(begin.waitForExistence(timeout: uiTimeout), "the last page should offer Get started")

        begin.tap()

        XCTAssertTrue(resultSnackbar.waitForExistence(timeout: uiTimeout), "the parent should report the finished flow")
        XCTAssertTrue(app.navigationBars[Self.homeNavTitle].waitForExistence(timeout: uiTimeout), "the parent should pop to home")
    }
}
