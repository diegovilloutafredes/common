//
//  CustomAlertViewControllerTests.swift
//

import UIKit
import XCTest
@testable import Common

@MainActor
final class CustomAlertViewControllerTests: XCTestCase {

    /// The content view holds no button, so the only button in the controller's view is the dimming backdrop.
    private func backdrop(of controller: CustomAlertViewController) throws -> UIButton {
        func buttons(in view: UIView) -> [UIButton] { view.subviews.flatMap { ($0 as? UIButton).map { [$0] } ?? buttons(in: $0) } }
        controller.loadViewIfNeeded()
        return try XCTUnwrap(buttons(in: controller.view).first, "the dimming backdrop")
    }

    func test_view_isModalForAccessibility() {
        let controller = CustomAlertViewController(contentView: UIView())

        controller.loadViewIfNeeded()

        XCTAssertTrue(controller.view.accessibilityViewIsModal, "assistive technologies must not reach the screen behind the alert")
    }

    /// Performs the escape action the way an assistive technology does: on the element, then up through the views
    /// that contain it, until one handles it.
    private func performEscape(from element: UIView) -> Bool {
        sequence(first: element, next: \.superview).contains { $0.accessibilityPerformEscape() }
    }

    func test_escape_withADismissalHandler_invokesItOnce_andReportsSuccess() {
        var requests = 0
        let content = UIView()
        let controller = CustomAlertViewController(contentView: content) { requests += 1 }
        controller.loadViewIfNeeded()

        XCTAssertTrue(performEscape(from: content))
        XCTAssertEqual(requests, 1)
    }

    func test_escape_withoutADismissalHandler_reportsThatNothingWasDismissed() {
        let content = UIView()
        let controller = CustomAlertViewController(contentView: content)
        controller.loadViewIfNeeded()

        XCTAssertFalse(performEscape(from: content))
    }

    /// The defect: the backdrop was a focusable button with no label, even when tapping it did nothing.
    func test_backdrop_withoutADismissalHandler_isNotAnAccessibilityElement() throws {
        let controller = CustomAlertViewController(contentView: UIView())

        XCTAssertFalse(try backdrop(of: controller).isAccessibilityElement)
    }

    /// Its tap is pinned where a host application delivers control actions (`AlertPresentationHostedTests`).
    func test_backdrop_withADismissalHandler_isAnAccessibilityElement() throws {
        let controller = CustomAlertViewController(contentView: UIView()) { }

        XCTAssertTrue(try backdrop(of: controller).isAccessibilityElement)
    }
}
