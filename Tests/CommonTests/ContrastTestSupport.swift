//
//  ContrastTestSupport.swift
//

import UIKit

/// WCAG 2 contrast arithmetic for the tests that judge the colors Common picks.
enum Contrast {
    private static func components(of color: UIColor, in traits: UITraitCollection) -> (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (red, green, blue, alpha)
    }

    /// The relative luminance of `color`, resolved for `traits`, ignoring its alpha.
    static func luminance(of color: UIColor, in traits: UITraitCollection) -> CGFloat {
        func linear(_ channel: CGFloat) -> CGFloat { channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4) }
        let rgba = components(of: color, in: traits)
        return 0.2126 * linear(rgba.red) + 0.7152 * linear(rgba.green) + 0.0722 * linear(rgba.blue)
    }

    /// The contrast ratio between two opaque colors, from 1 to 21.
    static func ratio(_ first: UIColor, _ second: UIColor, in traits: UITraitCollection) -> CGFloat {
        let luminances = [luminance(of: first, in: traits), luminance(of: second, in: traits)].sorted()
        return (luminances[1] + 0.05) / (luminances[0] + 0.05)
    }

    /// The opaque color seen when `color` is painted over an opaque `backdrop`.
    static func composite(_ color: UIColor, over backdrop: UIColor, in traits: UITraitCollection) -> UIColor {
        let top = components(of: color, in: traits)
        let bottom = components(of: backdrop, in: traits)
        func blend(_ over: CGFloat, _ under: CGFloat) -> CGFloat { over * top.alpha + under * (1 - top.alpha) }
        return UIColor(red: blend(top.red, bottom.red), green: blend(top.green, bottom.green), blue: blend(top.blue, bottom.blue), alpha: 1)
    }
}
