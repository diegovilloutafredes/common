//
//  SnackbarTests.swift
//

import UIKit
import XCTest
@testable import Common

@MainActor
final class SnackbarTests: XCTestCase {

    /// A window that counts its own layout passes.
    private final class LayoutCountingWindow: UIWindow {
        private(set) var layoutPasses: Int = .zero

        override func layoutSubviews() {
            layoutPasses += 1
            super.layoutSubviews()
        }
    }

    private var window: LayoutCountingWindow!
    private var originalHostWindow: (() -> UIWindow?)!
    private var originalAnnouncement: Handler<String>!
    private let announcements = AnnouncementRecorder()

    override func setUp() async throws {
        window = LayoutCountingWindow(frame: .init(x: 0, y: 0, width: 320, height: 640))
        window.makeKeyAndVisible()
        originalHostWindow = Snackbar.hostWindow
        Snackbar.hostWindow = { [weak window] in window }
        originalAnnouncement = AccessibilityAnnouncement.post
        AccessibilityAnnouncement.post = { [announcements] in announcements.messages.append($0) }
        // Animation completions run synchronously with animations disabled —
        // dismissal (spring + fade) becomes deterministic in the harness.
        UIView.setAnimationsEnabled(false)
    }

    override func tearDown() async throws {
        Snackbar.current?.dismiss()
        UIView.setAnimationsEnabled(true)
        Snackbar.hostWindow = originalHostWindow
        AccessibilityAnnouncement.post = originalAnnouncement
        ObservationMode.override = nil
        window.isHidden = true
        window = nil
    }

    private func snackbars() -> [SnackbarView] {
        window.subviews.compactMap { $0 as? SnackbarView }
    }

    // MARK: - Single dismissal

    /// The defect: dismiss() had no re-entry guard, so every extra call animated out again and fired onDismiss again.
    func test_dismissTwice_firesOnDismissOnce() throws {
        var dismissed = 0
        Snackbar.show(.init(message: "twice", onDismiss: { dismissed += 1 }))
        let snackbar = try XCTUnwrap(Snackbar.current)

        snackbar.dismiss()
        snackbar.dismiss()
        pumpRunLoop()

        XCTAssertEqual(dismissed, 1)
    }

    func test_replacedWhileDismissing_firesOnDismissOnce_andPresentsTheNewOne() throws {
        var firstDismissed = 0
        Snackbar.show(.init(message: "first", onDismiss: { firstDismissed += 1 }))
        let first = try XCTUnwrap(Snackbar.current)

        first.dismiss()
        Snackbar.show(.init(message: "second"))
        // The dismissal completion and the newer snackbar's slide-in land on later run-loop passes: poll them out.
        let deadline = Date(timeIntervalSinceNow: 2)
        while (firstDismissed == 0 || snackbars().count > 1) && Date() < deadline { pumpRunLoop() }
        pumpRunLoop()

        XCTAssertEqual(firstDismissed, 1)
        XCTAssertEqual(snackbars().count, 1)
        XCTAssertFalse(Snackbar.current === first)
        XCTAssertTrue(Snackbar.current === snackbars().first)
    }

    // MARK: - Keyboard placement

    /// The defect: the snackbar was pinned to the safe area, so it sat behind the keyboard while the user typed. It now
    /// follows a keyboard layout guide, but not the window's own: UIKit never positions that one (its frame stays
    /// zero), which put the snackbar above the top of the screen.
    func test_bottomEdge_followsAMaintainedKeyboardLayoutGuide() throws {
        Snackbar.show(.init(message: "above the keyboard"))
        let snackbar = try XCTUnwrap(Snackbar.current)

        let bottom = try XCTUnwrap(window.constraints.first { $0.firstItem === snackbar && $0.firstAttribute == .bottom })
        let guide = try XCTUnwrap(bottom.secondItem as? UIKeyboardLayoutGuide, "the bottom edge must follow a keyboard layout guide")
        XCTAssertEqual(bottom.secondAttribute, .top)
        XCTAssertFalse(guide.owningView is UIWindow, "a window's own keyboard layout guide is never positioned")
    }

    /// Dismissal removes everything the snackbar added to the window, including the view whose keyboard guide it follows.
    func test_dismissal_leavesTheWindowAsItFoundIt() throws {
        let before = window.subviews.count
        Snackbar.show(.init(message: "transient"))
        XCTAssertGreaterThan(window.subviews.count, before)

        try XCTUnwrap(Snackbar.current).dismiss()
        pumpRunLoop()

        XCTAssertEqual(window.subviews.count, before)
    }

    /// The same when the host window can no longer be resolved at dismissal time: the snackbar takes its no-animation
    /// path, and must still take its keyboard tracker with it.
    func test_dismissal_withoutHostWindow_leavesTheWindowAsItFoundIt() throws {
        let before = window.subviews.count
        Snackbar.show(.init(message: "orphaned"))
        Snackbar.hostWindow = { nil }

        try XCTUnwrap(Snackbar.current).dismiss()
        pumpRunLoop()

        XCTAssertEqual(window.subviews.count, before)
    }

    /// With no keyboard, the keyboard layout guide's top is the safe-area bottom, where the snackbar has always rested.
    func test_restsAtTheHostWindowsSafeAreaBottom() throws {
        Snackbar.show(.init(message: "resting"))
        let snackbar = try XCTUnwrap(Snackbar.current)
        window.layoutIfNeeded()

        XCTAssertEqual(snackbar.frame.maxY, window.bounds.height - window.safeAreaInsets.bottom, accuracy: 0.5)
    }

    /// Dismissal completions are delivered on a later run-loop pass even with
    /// animations disabled — pump briefly before asserting on post-dismiss state.
    private func pumpRunLoop(_ interval: TimeInterval = 0.05) {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: interval))
    }

    // MARK: - Single presentation (S1)

    func test_show_addsSingleSnackbarToHostWindow() {
        Snackbar.show(.init(message: "one"))

        XCTAssertEqual(snackbars().count, 1)
        XCTAssertTrue(Snackbar.current === snackbars().first)
    }

    func test_secondShow_dismissesFirst() {
        var firstDismissed = 0
        Snackbar.show(.init(message: "first", onDismiss: { firstDismissed += 1 }))

        Snackbar.show(.init(message: "second"))
        pumpRunLoop()

        XCTAssertEqual(firstDismissed, 1, "showing a snackbar must dismiss the one already on screen — they must not stack")
        XCTAssertEqual(snackbars().count, 1, "at most one snackbar may be on screen")
        XCTAssertTrue(Snackbar.current === snackbars().first)
    }

    // MARK: - Dismissal contract (S2)

    func test_show_withoutHostWindow_deliversOnDismissOnce() {
        Snackbar.hostWindow = { nil }
        var dismissed = 0

        Snackbar.show(.init(message: "orphan", onDismiss: { dismissed += 1 }))
        pumpRunLoop()

        XCTAssertEqual(dismissed, 1, "a snackbar that cannot show must still deliver onDismiss — callers awaiting dismissal must not stall")
        XCTAssertTrue(snackbars().isEmpty, "no snackbar may be installed without a host window")
    }

    // MARK: - Scroll-immune auto-dismiss (S3)

    func test_autoDismiss_firesDuringScrollTracking() {
        // Hostless bundle: UIKit hasn't put the tracking mode in the common set
        // (UIApplicationMain does that in a real app) — replicate it so the test
        // drives the production run-loop configuration.
        CFRunLoopAddCommonMode(CFRunLoopGetMain(), CFRunLoopMode(RunLoop.Mode.tracking.rawValue as CFString))
        var dismissed = 0
        Snackbar.show(.init(message: "scrolling", duration: .custom(0.05), onDismiss: { dismissed += 1 }))

        // Drive ONLY the tracking run-loop mode — what UIKit runs while the
        // user drags a scroll view. A timer scheduled in the default mode never
        // fires here; one registered in .common does.
        let deadline = Date(timeIntervalSinceNow: 2)
        while dismissed == 0 && Date() < deadline {
            RunLoop.main.run(mode: .tracking, before: Date(timeIntervalSinceNow: 0.05))
        }

        XCTAssertEqual(dismissed, 1, "the auto-dismiss timer must keep counting during scroll tracking (.common mode)")
    }

    // MARK: - Touch pass-through (S4)

    func test_touches_passThroughOutsideCard() {
        Snackbar.show(.init(message: "hit test"))
        guard let snackbar = snackbars().first else { return XCTFail("snackbar must be installed") }
        window.layoutIfNeeded()

        let sideStrip = CGPoint(x: 4, y: snackbar.bounds.midY)
        XCTAssertFalse(
            snackbar.point(inside: sideStrip, with: nil),
            "touches on the transparent strip beside the card must fall through to the UI beneath"
        )
    }

    func test_cardAndActionButton_remainInteractive() {
        var actioned = 0
        Snackbar.show(.init(message: "tap me", actionTitle: "Do", onAction: { actioned += 1 }))
        guard let snackbar = snackbars().first else { return XCTFail("snackbar must be installed") }
        window.layoutIfNeeded()

        XCTAssertTrue(
            snackbar.point(inside: CGPoint(x: snackbar.bounds.midX, y: snackbar.bounds.midY), with: nil),
            "the card itself must keep receiving touches"
        )

        guard let button = buttons(in: snackbar).first else { return XCTFail("action button must exist") }
        tap(button)
        // Dismissal completion lands on a later run-loop pass — poll it out
        // (same shape as test_showAfterDismiss_presentsFreshSnackbar).
        let deadline = Date(timeIntervalSinceNow: 2)
        while !snackbars().isEmpty && Date() < deadline { pumpRunLoop() }

        XCTAssertEqual(actioned, 1, "the action button must stay tappable after the hit-test carve-out")
        XCTAssertTrue(snackbars().isEmpty, "the action tap must still dismiss the snackbar")
    }

    /// `sendActions` routes through `UIApplication.shared.sendAction`, which is
    /// inert in this hostless test bundle — invoke the registered target-action
    /// pairs directly instead.
    private func tap(_ control: UIControl) {
        control.allTargets.forEach { target in
            control.actions(forTarget: target, forControlEvent: .touchUpInside)?.forEach {
                (target as NSObject).perform(Selector($0))
            }
        }
    }

    private func buttons(in view: UIView) -> [UIButton] {
        var found = [UIButton]()
        if let button = view as? UIButton { found.append(button) }
        view.subviews.forEach { found.append(contentsOf: buttons(in: $0)) }
        return found
    }

    func test_showAfterDismiss_presentsFreshSnackbar() {
        Snackbar.show(.init(message: "one"))
        Snackbar.current?.dismiss()
        // Dismissal completion lands on a later run-loop pass — poll it out.
        let deadline = Date(timeIntervalSinceNow: 2)
        while !snackbars().isEmpty && Date() < deadline { pumpRunLoop() }
        XCTAssertTrue(snackbars().isEmpty, "dismiss must remove the snackbar from the window")

        Snackbar.show(.init(message: "two"))

        XCTAssertEqual(snackbars().count, 1, "a dismissed snackbar must not break the next show")
        XCTAssertTrue(Snackbar.current === snackbars().first)
    }

    // MARK: - Slide-in on a later turn

    /// The defect: presenting laid out the whole host window right away, so a snackbar shown from a controller's
    /// update pass could lay that controller out again from inside its own pass.
    func test_show_doesNotLayOutTheHostWindowBeforeReturning() {
        window.layoutIfNeeded()
        let passesBefore = window.layoutPasses

        Snackbar.show(.init(message: "no layout yet"))

        XCTAssertEqual(window.layoutPasses, passesBefore)
    }

    func test_show_installsTheSnackbarHidden_andSlidesItInOnALaterTurn() throws {
        Snackbar.show(.init(message: "later"))
        let snackbar = try XCTUnwrap(Snackbar.current)

        XCTAssertTrue(snackbars().contains { $0 === snackbar }, "installed before show returns")
        XCTAssertTrue(snackbar.isHidden, "hidden until its slide-in starts")

        let deadline = Date(timeIntervalSinceNow: 2)
        while snackbar.isHidden && Date() < deadline { pumpRunLoop() }

        XCTAssertFalse(snackbar.isHidden)
    }

    func test_replacedInTheTurnItWasShown_neverSlidesIn() throws {
        var firstDismissed = 0
        Snackbar.show(.init(message: "first", onDismiss: { firstDismissed += 1 }))
        let first = try XCTUnwrap(Snackbar.current)

        Snackbar.show(.init(message: "second"))
        let second = try XCTUnwrap(Snackbar.current)
        // The first one's dismissal completion lands on a later run-loop pass: poll it out.
        let deadline = Date(timeIntervalSinceNow: 2)
        while (firstDismissed == 0 || second.isHidden) && Date() < deadline { pumpRunLoop() }

        XCTAssertTrue(first.isHidden, "the replaced snackbar's slide-in never started")
        XCTAssertEqual(firstDismissed, 1)
        XCTAssertFalse(second.isHidden, "the newer snackbar slid in")
    }

    // MARK: - Shown from an update pass

    /// Shows a snackbar from its hook and flags itself for another pass while doing so, as a handler that also changes
    /// observed state does. It uses `consume`, whose handler still holds the cursor, so a pass of this controller
    /// nested in the handler would trap on exclusive access.
    private final class ShowingViewController: BaseViewController {
        var event: ViewEvent<String>?
        private(set) var deepestPass: Int = .zero
        private var depth: Int = .zero
        private var cursor = ViewEventCursor()

        override func updateContent() {
            super.updateContent()
            depth += 1
            defer { depth -= 1 }
            deepestPass = max(deepestPass, depth)
            cursor.consume(event) { [weak self] message in
                self?.setNeedsContentUpdate()
                Snackbar.show(.init(message: message))
            }
        }
    }

    func test_manualMode_showingFromAnUpdatePass_doesNotRenderThatControllerInsideIt() {
        ObservationMode.override = .manual
        let vc = ShowingViewController()
        vc.event = .init("from the hook")
        window.rootViewController = vc

        window.layoutIfNeeded()
        pumpRunLoop()

        XCTAssertEqual(vc.deepestPass, 1)
        XCTAssertNotNil(Snackbar.current)
    }

    func test_nativeMode_showingFromAnUpdatePass_doesNotRenderThatControllerInsideIt() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("native path needs iOS 26") }
        ObservationMode.override = .native
        let vc = ShowingViewController()
        vc.event = .init("from the hook")
        window.rootViewController = vc

        window.layoutIfNeeded()
        pumpRunLoop()

        XCTAssertEqual(vc.deepestPass, 1)
        XCTAssertNotNil(Snackbar.current)
    }

    // MARK: - Announcement

    /// Turns the run loop until `count` announcements arrived: a snackbar slides in on a later main-actor turn.
    private func pumpUntilAnnounced(_ count: Int) {
        let deadline = Date(timeIntervalSinceNow: callbackDeliveryTimeout)
        while announcements.messages.count < count && Date() < deadline { pumpRunLoop() }
    }

    /// The defect: a snackbar showed for a few seconds and assistive technologies said nothing.
    func test_show_announcesTheMessageOnce() {
        Snackbar.show(.init(message: "Saved"))
        pumpUntilAnnounced(1)
        pumpRunLoop()

        XCTAssertEqual(announcements.messages, ["Saved"])
    }

    func test_show_withoutHostWindow_announcesNothing_andStillDismisses() {
        Snackbar.hostWindow = { nil }
        var dismissed = 0

        Snackbar.show(.init(message: "Nowhere", onDismiss: { dismissed += 1 }))
        pumpRunLoop()

        XCTAssertEqual(announcements.messages, [])
        XCTAssertEqual(dismissed, 1)
    }

    func test_secondSnackbar_announcesItsOwnMessage() {
        Snackbar.show(.init(message: "First"))
        pumpUntilAnnounced(1)
        Snackbar.show(.init(message: "Second"))
        pumpUntilAnnounced(2)

        XCTAssertEqual(announcements.messages, ["First", "Second"])
    }

    // MARK: - Contrast

    /// The defect: white text on the default background had 3.26:1 at best, below the 4.5:1 minimum for text.
    func test_defaultBackground_givesWhiteTextEnoughContrastInEveryAppearance() {
        let background = Snackbar.ViewModel(message: "Contrast").background

        for style in [UIUserInterfaceStyle.light, .dark] {
            for contrast in [UIAccessibilityContrast.normal, .high] {
                let traits = UITraitCollection { $0.userInterfaceStyle = style; $0.accessibilityContrast = contrast }
                for backdrop in [UIColor.white, .black] {
                    let card = Contrast.composite(background, over: backdrop, in: traits)
                    XCTAssertGreaterThanOrEqual(
                        Contrast.ratio(.white, card, in: traits), 4.5,
                        "style \(style.rawValue), contrast \(contrast.rawValue), over \(backdrop == .white ? "white" : "black")"
                    )
                }
            }
        }
    }
}
