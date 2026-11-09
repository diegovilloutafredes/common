//
//  PaddingLabel.swift
//

import UIKit

// MARK: - PaddingLabel
/// A `UILabel` that insets its text by a configurable ``UIEdgeInsets``.
///
/// `UILabel` has no built-in content insets; `PaddingLabel` adds them, which is
/// what you want for chips, tags, and badges. Round it with a fixed radius for a tag,
/// or call `setAsRoundedView()` with no radius for a pill, whose corners stay at half
/// its height:
///
/// ```swift
/// PaddingLabel(padding: .init(all: 4))
///     .text("NEW")
///     .backgroundColor(.systemPink)
///     .setAsRoundedView(radius: 4)
///
/// PaddingLabel(padding: .init(all: 8))
///     .text("Featured")
///     .textColor(.white)
///     .backgroundColor(.systemIndigo)
///     .setAsRoundedView()
/// ```
///
/// The padding is reflected in ``intrinsicContentSize`` and, unlike a plain
/// inset hack, in multi-line layout: wrapped text stays within the horizontal
/// insets because ``textRect(forBounds:limitedToNumberOfLines:)`` wraps against
/// the inset width.
///
/// The padding is physical: `left` and `right` stay on those sides in a right-to-left
/// layout (they are not mirrored to leading and trailing). Auto Layout's first baseline
/// includes the top padding, so a `firstBaselineAnchor` constraint lines up the text
/// itself, with the label's frame `padding.top` above it.
public final class PaddingLabel: UILabel {

    /// The insets applied around the text on every edge.
    public let padding: UIEdgeInsets

    /// Creates a label that insets its text by `padding` on all four edges.
    /// - Parameter padding: The content insets. Defaults to `.zero`, in which
    ///   case the label behaves like a plain `UILabel`.
    public init(padding: UIEdgeInsets = .zero) {
        self.padding = padding
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Draws the text inside the padded rect.
    public override func drawText(in rect: CGRect) {
        super.drawText(in: rect.insetClamped(by: padding))
    }

    // `intrinsicContentSize` is intentionally NOT overridden: `UILabel` derives
    // it from `textRect(forBounds:limitedToNumberOfLines:)`, so the override
    // below already accounts for the padding. Adding it here too double-counts it.
    /// Measures the text against the padded bounds and returns the rect grown by the padding.
    public override func textRect(forBounds bounds: CGRect, limitedToNumberOfLines numberOfLines: Int) -> CGRect {
        // Wrap against the inset width, then re-expand by the padding so the
        // label reserves room for the insets around the wrapped text.
        super.textRect(forBounds: bounds.insetClamped(by: padding), limitedToNumberOfLines: numberOfLines).outset(by: padding)
    }
}
