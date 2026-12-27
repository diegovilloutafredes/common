//
//  NSAttributedString+FillingMissingAttributes.swift
//

import Foundation

extension NSAttributedString {

    /// A copy with each default attribute added to the ranges that define no value for its key. A range that defines
    /// one keeps it, so the string's own styling survives where setting the attribute on a label would replace it.
    /// - Parameter defaults: The attributes (key-value pairs) to fill in.
    func fillingMissingAttributes(_ defaults: [Tuple<NSAttributedString.Key, Any>]) -> NSAttributedString {
        let filled = NSMutableAttributedString(attributedString: self)
        defaults.forEach { attribute in
            filled.enumerateAttribute(attribute.key, in: NSRange(location: .zero, length: filled.length)) { existing, range, _ in
                if existing.isNil { filled.apply(attribute, range: range) }
            }
        }
        return filled
    }
}
