//
//  BackButtonIconTests.swift
//

import UIKit
import XCTest
@testable import Common

@MainActor
final class BackButtonIconTests: XCTestCase {

    /// The image as an image view shows it in a layout direction, as PNG data: an image that mirrors in a
    /// right-to-left layout shows differently there.
    private func rendering(of image: UIImage?, direction: UITraitEnvironmentLayoutDirection) throws -> Data {
        let bounds = CGRect(x: 0, y: 0, width: 40, height: 40)
        let imageView = UIImageView(image: try XCTUnwrap(image).withTintColor(.black, renderingMode: .alwaysOriginal))
        imageView.frame = bounds
        imageView.contentMode = .center
        imageView.traitOverrides.layoutDirection = direction
        imageView.semanticContentAttribute = direction == .rightToLeft ? .forceRightToLeft : .forceLeftToRight
        imageView.updateTraitsIfNeeded()
        imageView.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat(for: imageView.traitCollection)
        format.scale = 1
        return try XCTUnwrap(UIGraphicsImageRenderer(bounds: bounds, format: format).image { imageView.layer.render(in: $0.cgContext) }.pngData())
    }

    /// The defect: the default icon was `arrow.left`, which points left in a right-to-left layout too.
    func test_defaultIcon_mirrorsInARightToLeftLayout() throws {
        let icon = UIViewController.BackButtonAddableDefaultValues.icon

        XCTAssertNotEqual(try rendering(of: icon, direction: .leftToRight), try rendering(of: icon, direction: .rightToLeft))
    }

    /// The control for the test above: this rendering does tell a mirroring image from one that never mirrors.
    func test_leftArrow_rendersTheSameInBothDirections() throws {
        let leftArrow = UIImage(systemName: "arrow.left")

        XCTAssertEqual(try rendering(of: leftArrow, direction: .leftToRight), try rendering(of: leftArrow, direction: .rightToLeft))
    }

    func test_defaultIcon_drawsAsTheLeftArrowInALeftToRightLayout() throws {
        let icon = UIViewController.BackButtonAddableDefaultValues.icon

        XCTAssertEqual(try rendering(of: icon, direction: .leftToRight), try rendering(of: UIImage(systemName: "arrow.left"), direction: .leftToRight))
    }

    func test_addBackButton_withoutAnIcon_usesTheDefault() throws {
        let controller = UIViewController()

        controller.addBackButton { }

        let image = controller.navigationItem.leftBarButtonItem?.image
        XCTAssertEqual(image?.flipsForRightToLeftLayoutDirection, true)
        XCTAssertEqual(try rendering(of: image, direction: .leftToRight), try rendering(of: UIImage(systemName: "arrow.left"), direction: .leftToRight))
    }

    func test_addBackButton_withAnIcon_usesItAsGiven() {
        let controller = UIViewController()
        let icon = UIImage(systemName: "xmark")

        controller.addBackButton(icon) { }

        XCTAssertTrue(controller.navigationItem.leftBarButtonItem?.image === icon)
    }
}
