//
//  AlertsUITests.swift
//

import XCTest

// MARK: - AlertsUITests

final class AlertsUITests: UITestCase {

    private var saveButton: XCUIElement { app.buttons["Save (fails after 3 s)"] }
    private var failureTitle: XCUIElement { app.staticTexts["Save Failed"] }

    override func setUp() {
        super.setUp()
        openModule("Alerts & Feedback", until: app.navigationBars["Alerts & Feedback"])
    }

    /// The failed save is a `ViewEvent`: the view model decides on it and the controller presents it from inside
    /// `updateContent()` (on iOS 26, UIKit's `updateProperties()` pass). A second save is a new event, so the alert
    /// presents again after dismissal.
    func test_failedSave_presentsFromTheHookAndAgainOnASecondSave() {
        scrollUntilVisible(saveButton)

        saveButton.tap()
        XCTAssertTrue(failureTitle.waitForExistence(timeout: uiTimeout))
        app.buttons["OK"].tap()
        XCTAssertTrue(failureTitle.waitForNonExistence(timeout: uiTimeout))

        XCTAssertTrue(saveButton.waitForExistence(timeout: uiTimeout))
        saveButton.tap()
        XCTAssertTrue(failureTitle.waitForExistence(timeout: uiTimeout))
        app.buttons["OK"].tap()
        XCTAssertTrue(failureTitle.waitForNonExistence(timeout: uiTimeout))
    }

    /// A failure that arrives while the detents sheet covers the screen waits for it: the controller takes the event
    /// only when it presents nothing, and the sheet's swipe-down dismissal re-runs its hook.
    func test_failedSave_underTheSheet_showsOnceTheSheetIsGone() {
        let sheetButton = app.buttons["Sheet with Detents"]
        scrollUntilVisible(sheetButton)
        XCTAssertTrue(saveButton.isHittable, "Save and the sheet button share a card, so no scroll falls between the taps")

        saveButton.tap()
        sheetButton.tap()
        let sheetTitle = app.staticTexts["Detents sheet"]
        XCTAssertTrue(sheetTitle.waitForExistence(timeout: uiTimeout))

        // The save fails 3 s after its tap. Waiting 5 s from here, after the sheet is up, outlasts that, so the
        // failure has arrived under the sheet by the time this check ends; a shorter wait would pass vacuously.
        XCTAssertFalse(failureTitle.waitForExistence(timeout: 5), "no alert while the sheet covers the screen")

        swipeSheetDown(from: sheetTitle)
        XCTAssertTrue(sheetTitle.waitForNonExistence(timeout: uiTimeout), "the swipe should dismiss the sheet")
        XCTAssertTrue(failureTitle.waitForExistence(timeout: uiTimeout), "the held failure shows once the sheet is gone")
        app.buttons["OK"].tap()
        XCTAssertTrue(failureTitle.waitForNonExistence(timeout: uiTimeout))
    }

    /// A custom alert without a dismissal handler: its title is read as static text and only its own button
    /// dismisses it.
    func test_mandatoryCustomAlert_showsItsTitleAndDismissesWithItsButton() {
        let button = app.buttons["Mandatory (no background tap)"]
        scrollUntilVisible(button)

        button.tap()
        let title = app.staticTexts["Mandatory Action"]
        XCTAssertTrue(title.waitForExistence(timeout: uiTimeout))

        app.buttons["I Understand"].tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: uiTimeout))
        XCTAssertTrue(button.isHittable, "the screen behind is reachable again once the alert is gone")
    }

    /// `presentAlertView(type:acceptTitle:cancelTitle:acceptAction:cancelAction:)` titles the buttons with the
    /// strings the controller passes.
    func test_alertWithActions_showsTheTitlesItWasGiven() {
        let button = app.buttons["Alert with Actions"]
        scrollUntilVisible(button)

        button.tap()
        let alert = app.alerts["Confirm"]
        XCTAssertTrue(alert.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(alert.buttons["Proceed"].exists, "the accept button should read the title the controller passed")
        XCTAssertTrue(alert.buttons["Not Now"].exists, "the cancel button should read the title the controller passed")

        alert.buttons["Not Now"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: uiTimeout))
    }
}
