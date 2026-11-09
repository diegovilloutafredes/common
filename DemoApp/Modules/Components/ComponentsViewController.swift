//
//  ComponentsViewController.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - ComponentsViewController
/// A static screen: no view model state to hold, so a `BaseViewController` that takes its output closure in its
/// initializer, and the coordinator creates it directly.
final class ComponentsViewController: BaseViewController {
    /// Navigation the coordinator answers.
    enum Requested { case goBack }

    private let onRequested: Handler<Requested>

    init(onRequested: @escaping Handler<Requested>) {
        self.onRequested = onRequested
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    // MARK: - GradientView demo
    private lazy var verticalGradient = GradientView()
        .with {
            $0.startColor = .systemBlue
            $0.endColor = .systemTeal
            $0.endLocation = 1
        }
        .round(radius: 12)
        .setConstraints { $0.set(height: 72) }
        .with { $0.accessibilityIdentifier = "gradientVertical" }

    private lazy var diagonalGradient = GradientView()
        .with {
            $0.startColor = .systemPurple
            $0.endColor = .systemOrange
            $0.endLocation = 1
            $0.horizontalMode = true
            $0.diagonalMode = true
        }
        .round(radius: 12)
        .setConstraints { $0.set(height: 72) }
        .with { $0.accessibilityIdentifier = "gradientDiagonal" }

    // MARK: - ProgressAnimationView demo
    private lazy var progressView = ProgressAnimationView()
        .backgroundColor(.systemGray5)
        .round(radius: 8)
        .setConstraints { $0.set(height: 16) }
        .with { $0.accessibilityIdentifier = "progressAnimationView" }

    private lazy var progressStatusLabel = UILabel()
        .text("Tap Animate to run a 1.5 s determinate sweep")
        .font(.systemFont(ofSize: 13))
        .textColor(.secondaryLabel)
        .numberOfLines(0)

    private lazy var progressButton = UIButton(
        configuration: .filled()
            .title("Animate")
            .baseBackgroundColor(.systemGreen)
            .cornerStyle(.capsule)
    )
    .onTap { [weak self] in guard let self else { return }; runProgressAnimation() }
    .setConstraints { $0.set(height: 44) }

    // MARK: - Layout
    @UIViewBuilder
    override var mainView: UIView {
        UIScrollView {
            VStack(
                margins: .init(top: 24, left: 16, bottom: 32, right: 16),
                spacing: 16
            ) {
                demoSection(
                    title: "GradientView",
                    description: "CAGradientLayer-backed view: configure colors, locations, and horizontal/diagonal direction."
                ) {
                    VStack(spacing: 12) {
                        verticalGradient
                        diagonalGradient
                    }
                }
                demoSection(
                    title: "Pills: PaddingLabel + setAsRoundedView()",
                    description: "PaddingLabel pads its text in measurement and drawing, so the padding survives compression and wrapping, and setAsRoundedView() with no radius keeps the corners at half the height."
                ) {
                    VStack(spacing: 12) {
                        HStack(alignment: .center, spacing: 8) {
                            pill("NEW", color: .black).font(.systemFont(ofSize: 12, weight: .bold))
                            pill("Featured", color: .systemIndigo)
                                .with { $0.accessibilityIdentifier = "pill.oneLine" }
                            pill("Sale", color: .systemPink)
                            UIView()
                        }
                        // A long text wraps inside the padding, and the corners follow the taller pill.
                        pill("A long pill wraps its text over several lines and keeps its padding on every side", color: .systemTeal)
                            .with { $0.accessibilityIdentifier = "pill.wrapping" }
                    }
                }
                demoSection(
                    title: "ProgressAnimationView",
                    description: "Gradient-based determinate progress animation with a completion callback."
                ) {
                    VStack(spacing: 12) {
                        progressView
                        progressStatusLabel
                        progressButton
                    }
                }
            }.setConstraints {
                $0.snap(to: $1)
                $0.setWidth(to: $1.widthAnchor)
            }
        }.setConstraints { $0.snap(to: $1) }
    }

    override func setupView() {
        super.setupView()
        set(title: "Components")
        view.backgroundColor(.systemBackground)
        // BackButtonAddable demo: replace the system back button with Common's. The tap fires the
        // screen's own request; the coordinator answers it by popping.
        addBackButton { [weak self] in guard let self else { return }; onRequested(.goBack) }
    }
}

// MARK: - Private
private extension ComponentsViewController {
    /// A pill: a `PaddingLabel`, which keeps its padding when compressed or wrapped, whose corners
    /// `setAsRoundedView()` keeps at half its height.
    func pill(_ text: String, color: UIColor) -> PaddingLabel {
        PaddingLabel(padding: .init(all: 8))
            .text(text)
            .font(.systemFont(ofSize: 16))
            .textColor(.white)
            .textAlignment(.center)
            .numberOfLines()
            .backgroundColor(color)
            .setAsRoundedView()
    }

    func runProgressAnimation() {
        progressStatusLabel.text("Animating…").textColor(.secondaryLabel)
        progressView.animate(
            progressColor: UIColor.systemGreen.cgColor,
            backgroundColor: UIColor.systemGray5.cgColor,
            duration: 1.5
        ) { [weak self] in
            guard let self else { return }
            progressStatusLabel.text("Completed ✓").textColor(.systemGreen)
        }
    }
}
