//
//  PillUILabel.swift
//

import UIKit

// MARK: - PillUILabel
/// A label with pill-shaped background and padding.
///
/// Deprecated: build a pill from ``PaddingLabel`` with `setAsRoundedView()`, which pads the text the same way, takes
/// any padding, and keeps the corners at half the height:
///
/// ```swift
/// PaddingLabel(padding: .init(all: 8))
///     .text("NEW")
///     .textColor(.white)
///     .backgroundColor(.black)
///     .setAsRoundedView()
/// ```
///
/// The padding is honored by measurement AND drawing (through the same code as
/// ``PaddingLabel``), so it survives Auto Layout width compression and multi-line
/// wrap instead of living only in the intrinsic size.
@available(*, deprecated, message: "A PaddingLabel with fixed 8-point padding and a default look. Use PaddingLabel(padding:) with setAsRoundedView().")
public final class PillUILabel: BaseLabel {
    private var verticalPad: CGFloat = 8
    private var horizontalPad: CGFloat = 8

    private var padding: UIEdgeInsets { .init(horizontal: horizontalPad, vertical: verticalPad) }

    public override func setupView() {
        backgroundColor(.black)
        font(.systemFont(ofSize: 16))
        numberOfLines()
        textAlignment(.center)
        textColor(.white)
        setAsRoundedView()
    }

    public override func drawText(in rect: CGRect) {
        super.drawText(in: rect.insetClamped(by: padding))
    }

    // `intrinsicContentSize` is intentionally NOT overridden: `UILabel` derives
    // it from `textRect(forBounds:limitedToNumberOfLines:)`, so the override
    // below already accounts for the padding. Adding it here too double-counts it.
    public override func textRect(forBounds bounds: CGRect, limitedToNumberOfLines numberOfLines: Int) -> CGRect {
        // Wrap against the inset width, then re-expand by the padding so the
        // label reserves room for the insets around the wrapped text.
        super.textRect(forBounds: bounds.insetClamped(by: padding), limitedToNumberOfLines: numberOfLines).outset(by: padding)
    }
}
