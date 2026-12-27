//
//  String+CapitalizingFirstLetter.swift
//

import Foundation

extension String {
    
    /// Capitalizes the first letter of each word in the string, with the casing rules of the user's locale.
    /// Words are assumed to be separated by spaces.
    public var capitalizingFirstLetter: String { capitalizingFirstLetter(with: .current) }

    /// `capitalizingFirstLetter` with the casing rules of `locale`.
    func capitalizingFirstLetter(with locale: Locale) -> String {
        split(separator: " ")
        .map { $0.prefix(1).uppercased(with: locale) + $0.lowercased(with: locale).dropFirst() }
        .joined(separator: " ")
    }
}
