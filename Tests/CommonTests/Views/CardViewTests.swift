//
//  CardViewTests.swift
//

import UIKit
import XCTest
@testable import Common

@MainActor
final class CardViewTests: XCTestCase {

    private let dark = UITraitCollection(userInterfaceStyle: .dark)

    private func label(in view: UIView, text: String) throws -> UILabel {
        func labels(in view: UIView) -> [UILabel] { view.subviews.flatMap { ($0 as? UILabel).map { [$0] } ?? labels(in: $0) } }
        return try XCTUnwrap(labels(in: view).first { $0.attributedText?.string == text }, "the label showing \(text)")
    }

    private func textColor(of label: UILabel, at location: Int) throws -> UIColor {
        let color = label.attributedText?.attribute(.foregroundColor, at: location, effectiveRange: nil) as? UIColor
        return try XCTUnwrap(color, "the text color at \(location)")
    }

    private func assertColor(_ color: UIColor, equals expected: UIColor, line: UInt = #line) {
        func rgba(_ color: UIColor) -> [CGFloat] {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            color.resolvedColor(with: dark).getRed(&r, green: &g, blue: &b, alpha: &a)
            return [r, g, b, a]
        }
        zip(rgba(color), rgba(expected)).forEach { XCTAssertEqual($0, $1, accuracy: 0.001, line: line) }
    }

    /// The defect: an attributed title without a color took the label color, white in dark mode, on a card that is
    /// white in every appearance.
    func test_attributedTitleAndContent_withoutAColor_areBlackInDarkAppearance() throws {
        let card = CardView(viewModel: CardViewModelPayload(
            attributedTitle: NSAttributedString(string: "Title"),
            attributedContent: NSAttributedString(string: "Content")
        ))

        assertColor(try textColor(of: try label(in: card, text: "Title"), at: 0), equals: .black)
        assertColor(try textColor(of: try label(in: card, text: "Content"), at: 0), equals: .black)
    }

    func test_attributedContent_keepsTheColorARangeDefines() throws {
        let content = NSMutableAttributedString(string: "Red plain")
        content.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 0, length: 3))
        let card = CardView(viewModel: CardViewModelPayload(attributedContent: content))

        let contentLabel = try label(in: card, text: "Red plain")
        assertColor(try textColor(of: contentLabel, at: 0), equals: .red)
        assertColor(try textColor(of: contentLabel, at: 5), equals: .black)
    }

    func test_plainTitleAndContent_areBlack() throws {
        let card = CardView(viewModel: CardViewModelPayload(title: "Title", content: "Content"))

        assertColor(try XCTUnwrap(try label(in: card, text: "Title").textColor), equals: .black)
        assertColor(try XCTUnwrap(try label(in: card, text: "Content").textColor), equals: .black)
    }
}
