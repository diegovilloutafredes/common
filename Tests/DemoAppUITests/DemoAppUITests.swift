//
//  DemoAppUITests.swift
//

import XCTest

final class DemoAppUITests: UITestCase {

    /// All 16 home rows, in HomeViewModel's order — the single source of truth
    /// for module-existence assertions. A renamed or removed row must break
    /// HERE, loudly, not silently shrink coverage.
    static let allModules = [
        "Declarative UI", "Networking", "Storage", "Alerts & Feedback",
        "Auth", "Extensions", "Onboarding", "Forms & TextFields",
        "Lists & Cells", "Utilities", "Camera", "Coordinator", "Image Loading",
        "Typography", "Components", "Observation"
    ]

    // MARK: - Navigation

    func test_homeScreen_showsAllModules() {
        for module in Self.allModules {
            scrollUntilVisible(app.staticTexts[module])
            XCTAssertTrue(app.staticTexts[module].exists, "Missing module: \(module)")
        }
    }

    /// One parameterized test replaces the seven near-identical per-module push/pop tests.
    /// The coordinator push/pop/set stack mechanics and child lifecycle are unit-tested in
    /// BaseCoordinatorTests; this only confirms each module is wired into the live app and
    /// returns home on back.
    func test_navigation_eachModule_pushesAndPopsBackHome() {
        let modules = [
            "Declarative UI", "Networking", "Storage", "Alerts & Feedback",
            "Extensions", "Lists & Cells", "Onboarding", "Utilities", "Components"
        ]
        for module in modules {
            // Route through openModule (reset-to-top + retry) like every other navigation,
            // so this high-traffic loop can't momentum-miss a tap. The landmark is the
            // pushed screen's own nav title — proof the RIGHT module opened, not merely
            // that "something pushed". Exception: Onboarding sets no nav title, so its
            // landmark falls back to the back button (absent on home, present after a push).
            let landmark: XCUIElement = module == "Onboarding"
                ? app.navigationBars.buttons.firstMatch
                : app.navigationBars[module]
            openModule(module, until: landmark)

            app.navigationBars.buttons.firstMatch.tap()

            XCTAssertTrue(app.staticTexts[module].waitForExistence(timeout: uiTimeout), "Should return home after popping \(module)")
        }
    }

    // (The separate callback-fetch and async-fetch smoke tests were removed:
    // their "status changed" predicate matched the permanent header label, so
    // they asserted nothing the refetch test below doesn't prove with honest
    // per-method CONTAINS predicates and waited cell existence.)

    // MARK: - Networking — re-fetch clears and reloads per method

    func test_networking_refetch_reloadsAndReflectsMethod() {
        let fetch = app.buttons["Fetch Posts"]
        openModule("Networking", until: fetch)

        // Callback fetch loads the list; status mentions callback (or mock/error offline).
        fetch.tap()
        let callbackDone = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] 'callback' OR label CONTAINS[c] 'mock' OR label CONTAINS[c] 'error'")
        ).firstMatch
        XCTAssertTrue(callbackDone.waitForExistence(timeout: networkTimeout), "Callback fetch should complete")
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: networkTimeout), "Callback fetch should load posts")

        // Switching method and re-fetching deletes the data and reloads it; the async-method
        // status only appears because a fresh fetch ran (the list was cleared first).
        app.segmentedControls.firstMatch.buttons["Async"].tap()
        fetch.tap()
        let asyncDone = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] 'async' OR label CONTAINS[c] 'mock' OR label CONTAINS[c] 'error'")
        ).firstMatch
        XCTAssertTrue(asyncDone.waitForExistence(timeout: networkTimeout), "Async re-fetch should complete")
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: networkTimeout), "Async re-fetch should reload posts")
    }

    /// The DELETE is requested as `EmptyResponse`, so a 2xx succeeds without its body being decoded. Offline, the
    /// status reports the failure instead; either outcome proves the request ran and reported.
    func test_networking_delete_reportsStatus() {
        let delete = app.buttons["Delete"]
        openModule("Networking", until: delete)

        delete.tap()

        let status = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH 'Deleted post' OR label BEGINSWITH 'Delete failed'")
        ).firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: networkTimeout), "the DELETE should report its outcome")
    }

    // MARK: - Storage — UserDefaults

    func test_storage_userDefaults_saveReadDelete() {
        navigateToStorage()
        exerciseStorageBackend(index: 0, name: "UserDefaults")
    }

    // MARK: - Storage — FileStorage

    func test_storage_fileStorage_saveReadDelete() {
        navigateToStorage()
        let fileStorageSave = app.buttons.matching(identifier: "Save").element(boundBy: 1)
        scrollUntilVisible(fileStorageSave)
        exerciseStorageBackend(index: 1, name: "FileStorage")
    }

    // MARK: - Storage — Keychain

    func test_storage_keychain_saveReadDelete() {
        navigateToStorage()
        // Scroll until the Keychain Save button is hittable
        let keychainSave = app.buttons.matching(identifier: "Save").element(boundBy: 2)
        scrollUntilVisible(keychainSave)
        // DOCUMENTED TOLERANCE: on unsigned simulator test builds
        // (CODE_SIGNING_ALLOWED=NO) the keychain reports a successful save but
        // the item does not persist, so Read legitimately answers "Nothing
        // stored in" — verified empirically 2026-07 by tightening this to
        // ["Read:"] and watching it fail. The tolerance covers that environment
        // limitation ONLY; the save→read round-trip is a known sim-signing gap,
        // not a covered behavior.
        exerciseStorageBackend(index: 2, name: "Keychain", readPrefixes: ["Read:", "Nothing stored in"])
    }

    // MARK: - Storage — InMemory + direct KeychainWrapper cards

    /// InMemory is the one backend immune to the sim-keychain caveat, so its
    /// full save→read→delete round-trip is honestly assertable.
    func test_storage_inMemory_saveReadDelete() {
        navigateToStorage()
        let inMemorySave = app.buttons.matching(identifier: "Save").element(boundBy: 3)
        scrollUntilVisible(inMemorySave)
        exerciseStorageBackend(index: 3, name: "InMemory")
    }

    func test_storage_directKeychainCard_buttonsWired() {
        navigateToStorage()
        let directSave = app.buttons.matching(identifier: "Save").element(boundBy: 4)
        scrollUntilVisible(directSave)
        XCTAssertTrue(app.staticTexts["KeychainWrapper (direct)"].exists)

        directSave.tap()
        // Direct-card snackbars use their own wording ("Saved \"<secret>\"") —
        // distinct from the typed cards' "Saved to <title>".
        waitForSnackbar(prefixes: ["Saved \""], label: "Save", backend: "KeychainWrapper direct")

        app.buttons.matching(identifier: "Delete").element(boundBy: 4).tap()
        waitForSnackbar(prefixes: ["Deleted from Keychain"], label: "Delete", backend: "KeychainWrapper direct")
    }

    /// Verifies the Auth screen renders its nav bar + primary controls.
    /// Layout correctness ("not stretched") is a visual check via the attached screenshot —
    /// it is not (and cannot be) programmatically asserted via XCUITest.
    /// The Apple button's sign-in runs in the controller, which hands the outcome to the view model; the DemoApp has
    /// no Sign in with Apple entitlement, so on the simulator the outcome is a failure the screen reports.
    func test_auth_screenRenders() {
        openModule("Auth", until: app.navigationBars["Auth"])
        XCTAssertTrue(app.buttons["Authenticate"].exists, "Authenticate button should render")
        XCTAssertTrue(app.buttons["appleSignInButton"].exists, "Apple sign-in button should render as a button")
        XCTAssertEqual(app.buttons["appleSignInButton"].label, "Sign in with Apple",
                       "the wrapper must expose the inner Apple button's label to assistive tech")
        add(XCTAttachment(screenshot: app.screenshot()))

        app.buttons["appleSignInButton"].tap()
        let outcome = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH 'Apple sign-in failed' OR label BEGINSWITH 'Signed in as'")
        ).firstMatch
        XCTAssertTrue(outcome.waitForExistence(timeout: uiTimeout), "the sign-in's outcome should replace the status text")
    }

    /// The Camera screen must open WITHOUT triggering a permission prompt —
    /// the session only starts on the user-initiated Start tap (never tapped here).
    func test_camera_screenRendersWithoutPermissionPrompt() {
        openModule("Camera", until: app.navigationBars["Camera"])
        XCTAssertTrue(app.buttons["Start Camera"].exists, "Start button should render")
        XCTAssertTrue(app.otherElements["cameraPreview"].exists, "PreviewView should render")
        XCTAssertFalse(app.alerts.element.exists, "opening the screen must not request camera permission")
    }

    // MARK: - Extensions screen demos

    func test_extensions_sectionTitlesVisible() {
        navigateToExtensions()

        let expectedSections = [
            "UISwitch.onValueChanged",
            "UISlider.onValueChanged",
            "Int.asCurrency + .asDecimalNumber",
            "String.isValidEmail",
            "Bundle.appVersion / .displayName / .buildNumber",
            "Date.toString(with:) + .epochTime",
            "UIColor.inverted",
            "NSObject.observe(_:action:) + .post(_:)",
            ".round() + .shadow()",
            "setAsRoundedView — pill shape + clipsToBounds caveat",
            "maskedCorners — selective corner rounding",
            "borderColor + borderWidth",
            ".text() + .font() + .textColor()",
            ".onTap { } + UIButton.Configuration",
            ".setRatio()",
            ".randomBackgroundColor()",
            ".withAlphaComponent()",
            "CGFloat.DefaultValues + TimeInterval.DefaultValues",
            "Array+FloatingPoint — .sum / .average / .standardDeviation",
            "String.hyphened + .isRUT + .formatAsRUT()",
        ]

        for title in expectedSections {
            scrollUntilVisible(app.staticTexts[title])
            XCTAssertTrue(app.staticTexts[title].exists, "Missing section: \(title)")
        }

        add(XCTAttachment(screenshot: app.screenshot()))
    }

    func test_extensions_switch_togglesLabel() {
        navigateToExtensions()
        let toggle = app.switches.firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.staticTexts["OFF"].exists)
        toggle.tap()
        XCTAssertTrue(app.staticTexts["ON"].waitForExistence(timeout: uiTimeout))
        toggle.tap()
        XCTAssertTrue(app.staticTexts["OFF"].waitForExistence(timeout: uiTimeout))
    }

    func test_extensions_notificationButton_updatesLabel() {
        navigateToExtensions()
        let button = app.buttons["Post notification"]
        scrollUntilVisible(button)
        XCTAssertTrue(button.exists)
        XCTAssertTrue(app.staticTexts["Waiting for notification…"].exists)
        button.tap()
        let received = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Received at'")).firstMatch
        XCTAssertTrue(received.waitForExistence(timeout: uiTimeout))
    }

    func test_extensions_tapMeButton_showsSnackbar() {
        navigateToExtensions()
        let button = app.buttons["Tap me"]
        scrollUntilVisible(button)
        button.tap()
        let snackbar = app.staticTexts["Button tapped!"]
        XCTAssertTrue(snackbar.waitForExistence(timeout: uiTimeout))
    }

    // MARK: - Components

    func test_components_sectionsRenderAndProgressCompletes() {
        openModule("Components", until: app.navigationBars["Components"])
        // Concrete component instances (by identifier), not the section titles —
        // a section whose component failed to build still shows its title.
        XCTAssertTrue(app.otherElements["gradientVertical"].waitForExistence(timeout: uiTimeout),
                      "the vertical GradientView instance must render")
        XCTAssertTrue(app.otherElements["gradientDiagonal"].exists,
                      "the diagonal GradientView instance must render")
        XCTAssertTrue(app.staticTexts["NEW"].exists && app.staticTexts["Featured"].exists && app.staticTexts["Sale"].exists,
                      "all three pills must render their text")
        scrollUntilVisible(app.buttons["Animate"])
        XCTAssertTrue(app.otherElements["progressAnimationView"].exists,
                      "the ProgressAnimationView instance must render")
        app.buttons["Animate"].tap()
        // The 1.5 s animation's completion updates the status label — proof the
        // CAAnimationDelegate completion path fires, not merely that the tap landed.
        XCTAssertTrue(app.staticTexts["Completed ✓"].waitForExistence(timeout: uiTimeout))
    }

    /// A long pill wraps inside its padding: it ends up taller than a one-line pill in the same card.
    func test_components_longPill_wrapsOverSeveralLines() {
        openModule("Components", until: app.navigationBars["Components"])
        let oneLine = app.staticTexts["pill.oneLine"]
        let wrapping = app.staticTexts["pill.wrapping"]
        scrollUntilVisible(wrapping)
        XCTAssertTrue(oneLine.exists && wrapping.exists, "both pills should render")
        XCTAssertGreaterThan(wrapping.frame.height, oneLine.frame.height * 1.5, "the long pill should wrap")
    }

    // MARK: - Utilities

    func test_utilities_sectionTitlesVisible() {
        navigateToUtilities()
        XCTAssertTrue(app.staticTexts["Debouncer.debounce(seconds:function:)"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.staticTexts["UIDatePicker.onValueChanged(_:)"].exists)
        XCTAssertTrue(app.staticTexts["CircularActivityIndicatorView"].exists)
        scrollUntilVisible(app.staticTexts["Animations: properties & a constraint"])
        XCTAssertTrue(app.staticTexts["Animations: properties & a constraint"].exists)
        scrollUntilVisible(app.staticTexts["Shake & Vibrate"])
        XCTAssertTrue(app.staticTexts["Logger"].exists)
        XCTAssertTrue(app.staticTexts["Shake & Vibrate"].exists)
        add(XCTAttachment(screenshot: app.screenshot()))
    }

    /// The Logger demo's label update is deterministic UI wiring — the console
    /// output itself is unassertable from XCUITest, the label is the proxy.
    func test_utilities_loggerEmit_updatesStatusLabel() {
        navigateToUtilities()
        scrollUntilVisible(app.buttons["Emit Log Frame"])
        app.buttons["Emit Log Frame"].tap()
        XCTAssertTrue(
            app.staticTexts["Emitted frame #1 — check the Xcode console"].waitForExistence(timeout: uiTimeout),
            "tapping Emit Log Frame must update the status label"
        )
    }

    /// XCUITest cannot read a view's alpha, so this is a smoke test: triggering the fade
    /// animation must not crash the screen and the control must stay responsive afterward.
    func test_utilities_fadeAnimation_doesNotCrash() {
        navigateToUtilities()
        scrollUntilVisible(app.buttons["Fade"])
        let fade = app.buttons["Fade"]
        fade.tap()
        XCTAssertTrue(fade.waitForExistence(timeout: uiTimeout), "Fade control must remain after the animation")
        XCTAssertTrue(fade.isHittable, "Fade control must stay responsive after the animation")
    }

    func test_utilities_animate_constraintExpand() {
        navigateToUtilities()
        scrollUntilVisible(app.buttons["Expand"])
        XCTAssertTrue(app.buttons["Expand"].exists)
        app.buttons["Expand"].tap()
        XCTAssertTrue(app.buttons["Collapse"].waitForExistence(timeout: uiTimeout))
        app.buttons["Collapse"].tap()
        XCTAssertTrue(app.buttons["Expand"].waitForExistence(timeout: uiTimeout))
    }

    func test_utilities_debouncer_updatesLabel() {
        navigateToUtilities()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout))
        field.tap()
        field.typeText("Hello")
        let debounced = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Debounced:'")).firstMatch
        XCTAssertTrue(debounced.waitForExistence(timeout: uiTimeout), "Debounced label should update after typing")
    }

    func test_utilities_spinner_toggles() {
        navigateToUtilities()
        let startButton = app.buttons["Start Spinner"]
        scrollUntilVisible(startButton)
        XCTAssertTrue(startButton.exists)
        startButton.tap()
        XCTAssertTrue(app.buttons["Stop Spinner"].waitForExistence(timeout: uiTimeout))
        app.buttons["Stop Spinner"].tap()
        XCTAssertTrue(app.buttons["Start Spinner"].waitForExistence(timeout: uiTimeout))
    }

    // MARK: - Lists & Cells

    func test_lists_rendersItems() {
        navigateToLists()
        XCTAssertTrue(app.staticTexts["List Item 1"].waitForExistence(timeout: uiTimeout), "First item should be visible")
        XCTAssertGreaterThan(app.cells.count, 0, "List should have cells")
    }

    func test_lists_sectionHeadersVisible() {
        navigateToLists()
        XCTAssertTrue(app.staticTexts["RECENT"].waitForExistence(timeout: uiTimeout), "Recent section header should be visible")
        scrollUntilVisible(app.staticTexts["ALL ITEMS (15)"])
        XCTAssertTrue(app.staticTexts["ALL ITEMS (15)"].exists, "All Items section header should be visible")
    }

    func test_lists_tapItem_showsSnackbar() {
        navigateToLists()
        XCTAssertTrue(app.staticTexts["List Item 1"].waitForExistence(timeout: uiTimeout))
        app.staticTexts["List Item 1"].firstMatch.tap()
        let snackbar = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Tapped:'")).firstMatch
        XCTAssertTrue(snackbar.waitForExistence(timeout: uiTimeout), "Snackbar should appear after tapping a list item")
    }

    func test_lists_pullToRefresh_addsSixItems() {
        navigateToLists()
        // The "ALL ITEMS" header reflects the item count; it starts at 15.
        scrollUntilVisible(app.staticTexts["ALL ITEMS (15)"])
        XCTAssertTrue(app.staticTexts["ALL ITEMS (15)"].exists, "List should start with 15 items")

        // Return to the top, then trigger pull-to-refresh with a deliberate long drag — a quick
        // swipeDown doesn't pull far enough to trip UIRefreshControl. Refresh prepends 6 items.
        let list = app.collectionViews.firstMatch
        for _ in 0..<8 { list.swipeDown() }
        let top = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        let bottom = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        top.press(forDuration: 0.1, thenDragTo: bottom)

        // The header count must grow 15 -> 21 after the 1.2s refresh. Give it time before
        // scrolling away, then scroll down to the (moved) section header if needed.
        let updatedHeader = app.staticTexts["ALL ITEMS (21)"]
        var swipes = 0
        while !updatedHeader.waitForExistence(timeout: uiTimeout) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(updatedHeader.exists,
                      "Pull-to-refresh must add 6 items — header should read ALL ITEMS (21)")
    }

    // MARK: - Forms & TextFields — FieldsValidator

    func test_forms_crossFieldValidation_andSubmitGating() {
        navigateToForms()

        let submit = app.buttons["Submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: uiTimeout))
        XCTAssertFalse(submit.isEnabled, "Submit should start disabled on an empty form")

        let name = app.textFields["Full Name"]
        let email = app.textFields["Email Address"]
        let password = app.secureTextFields["Password (min 6 chars)"]
        let confirm = app.secureTextFields["Confirm Password"]

        name.tap(); name.typeText("Jane")
        email.tap(); email.typeText("jane@example.com")
        password.tap(); password.typeText("secret1")
        confirm.tap(); confirm.typeText("secret2") // mismatch

        // Cross-field .matches fails → error shown, submit still disabled.
        XCTAssertTrue(app.staticTexts["Passwords must match"].waitForExistence(timeout: uiTimeout))
        XCTAssertFalse(submit.isEnabled)

        // Fix the confirmation → error clears reactively, submit enables.
        confirm.tap()
        confirm.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8))
        confirm.typeText("secret1")

        XCTAssertTrue(app.staticTexts["Passwords must match"].waitForNonExistence(timeout: 3))

        // The DNI field validates as a RUT: an invalid one shows the rule's message and keeps submit disabled.
        let dni = app.textFields["dniField"]
        dni.tap(); dni.typeText("111111112")
        let rutMessage = app.staticTexts["Enter a valid RUT, like 11.111.111-1"]
        XCTAssertTrue(rutMessage.waitForExistence(timeout: uiTimeout), "an invalid RUT should show the .rut message")
        XCTAssertFalse(submit.isEnabled, "an invalid RUT should keep submit disabled")

        // Fixing the verifying digit makes it valid: the message clears and submit enables.
        dni.typeText(XCUIKeyboardKey.delete.rawValue)
        dni.typeText("1")
        XCTAssertTrue(rutMessage.waitForNonExistence(timeout: 3))
        XCTAssertTrue(submit.isEnabled, "Submit should enable once every field is valid")
    }
}

// MARK: - Extensions helpers

private extension DemoAppUITests {

    func navigateToExtensions() {
        openModule("Extensions", until: app.navigationBars["Extensions"])
    }

    func navigateToLists() {
        openModule("Lists & Cells", until: app.navigationBars["Lists & Cells"])
    }

    func navigateToUtilities() {
        openModule("Utilities", until: app.navigationBars["Utilities"])
    }
}

// MARK: - Forms helpers

private extension DemoAppUITests {

    func navigateToForms() {
        openModule("Forms & TextFields", until: app.buttons["Submit"])
    }
}

// MARK: - Storage helpers

private extension DemoAppUITests {

    func navigateToStorage() {
        openModule("Storage", until: app.staticTexts["UserDefaults"])
    }

    func exerciseStorageBackend(index: Int, name: String, readPrefixes: [String] = ["Read:"]) {
        let save   = app.buttons.matching(identifier: "Save").element(boundBy: index)
        let read   = app.buttons.matching(identifier: "Read").element(boundBy: index)
        let delete = app.buttons.matching(identifier: "Delete").element(boundBy: index)

        XCTAssertTrue(save.waitForExistence(timeout: uiTimeout), "\(name) Save button should exist")

        // The full "Saved to <name>" text (not just the shared prefix) is what
        // catches positional drift: if the cards reorder, boundBy taps a
        // different backend and the mismatched title fails here instead of
        // silently exercising the wrong store.
        save.tap()
        waitForSnackbar(prefixes: ["Saved to \(name)"], label: "Save", backend: name)

        read.tap()
        waitForSnackbar(prefixes: readPrefixes, label: "Read", backend: name)

        delete.tap()
        waitForSnackbar(prefixes: ["Deleted from \(name)"], label: "Delete", backend: name)
    }

    func waitForSnackbar(prefixes: [String], label: String, backend: String) {
        let subpredicates = prefixes.map { NSPredicate(format: "label BEGINSWITH %@", $0) }
        let predicate = NSCompoundPredicate(orPredicateWithSubpredicates: subpredicates)
        let snackbar = app.staticTexts.matching(predicate).firstMatch
        XCTAssertTrue(snackbar.waitForExistence(timeout: uiTimeout), "\(label) snackbar should appear for \(backend)")
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: snackbar)
        waitForExpectations(timeout: 5)
    }
}
