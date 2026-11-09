//
//  DemoSection.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - demoSection
/// A demo card: a title and a description above the demo itself. The catalog screens (Components, Declarative UI,
/// Extensions, Observation and Utilities) build their sections with it.
@MainActor
func demoSection(title: String, description: String, @UIViewBuilder content: () -> UIView) -> UIView {
    VStack(margins: .init(all: 12), spacing: 8) {
        UILabel(title).font(.boldSystemFont(ofSize: 14)).textColor(.label).numberOfLines(0)
        UILabel(description).font(.systemFont(ofSize: 12)).textColor(.secondaryLabel).numberOfLines(0)
        content()
    }
    .backgroundColor(.secondarySystemBackground)
    .round(radius: 12)
}
