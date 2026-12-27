//
//  String+CapitalizingFirstLetterTests.swift
//

import XCTest
@testable import Common

final class StringCapitalizingFirstLetterTests: XCTestCase {

    /// The defect: the casing ignored the locale, so Turkish got "Istanbul Ilk".
    func test_turkishLocale_usesItsCasingRules() {
        XCTAssertEqual("istanbul ilk".capitalizingFirstLetter(with: Locale(identifier: "tr")), "İstanbul İlk")
    }

    func test_englishLocale_capitalizesEachWord() {
        XCTAssertEqual("hELLO wORLD".capitalizingFirstLetter(with: Locale(identifier: "en")), "Hello World")
    }

    func test_property_usesTheCurrentLocale() {
        XCTAssertEqual("hELLO wORLD".capitalizingFirstLetter, "hELLO wORLD".capitalizingFirstLetter(with: .current))
    }
}
