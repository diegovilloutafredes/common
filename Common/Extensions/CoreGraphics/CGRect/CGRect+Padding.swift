//
//  CGRect+Padding.swift
//

import UIKit

// The padding arithmetic of the padded labels (`PaddingLabel`, and the deprecated `PillUILabel`), in one place so the
// two can't drift. Both go through `inset(by:)`, which is plain arithmetic on the origin and size; `insetBy(dx:dy:)`
// returns `.null` when the size goes negative, so it can't stand in for it here.
extension CGRect {

    /// Returns the rectangle inset by `padding`, its size clamped at zero.
    ///
    /// A rect smaller than the padding must never reach `UILabel` with a negative size, which collapses its measurement
    /// (zero-height text under width compression).
    func insetClamped(by padding: UIEdgeInsets) -> CGRect {
        var rect = inset(by: padding)
        rect.size.width = max(0, rect.size.width)
        rect.size.height = max(0, rect.size.height)
        return rect
    }

    /// Returns the rectangle grown by `padding` on every edge: the room a padded label reserves around the text it
    /// measured.
    func outset(by padding: UIEdgeInsets) -> CGRect {
        inset(by: .init(top: -padding.top, left: -padding.left, bottom: -padding.bottom, right: -padding.right))
    }
}
