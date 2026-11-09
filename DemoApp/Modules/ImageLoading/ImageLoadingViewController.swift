//
//  ImageLoadingViewController.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - ImageLoadingViewController

final class ImageLoadingViewController: BaseCollectionViewableViewController<ImageLoadingViewModelProtocol> {

    private lazy var list = VList(dataSource: self, delegate: self)
        .register(ImageDemoCell.self)
        .register(ListSectionHeaderView.self, kind: .header)
        .with { $0.accessibilityIdentifier = "imageLoadingList" }

    // MARK: - GIFImageView demo
    private lazy var gifImageView = GIFImageView()
        .contentMode(.scaleAspectFit)
        .setConstraints { $0.set(width: 64); $0.set(height: 64) }
        .with { $0.accessibilityIdentifier = "gifImage" }

    /// `isPlayingGIF` isn't observable, so the Pause and Play handlers write it here after they act on the view.
    private lazy var gifStatusLabel = UILabel()
        .font(.monospacedSystemFont(ofSize: 11, weight: .regular))
        .textColor(.secondaryLabel)
        .with { $0.accessibilityIdentifier = "gifStatus" }

    private lazy var gifBanner = HStack(
        alignment: .center,
        margins: .init(horizontal: 16, vertical: 12),
        spacing: 12
    ) {
        gifImageView
        VStack(spacing: 2) {
            UILabel("GIFImageView")
                .font(.systemFont(ofSize: 14, weight: .semibold))
                .textColor(.label)
            UILabel("on-demand frame decode · pauses off-screen")
                .font(.systemFont(ofSize: 11))
                .textColor(.tertiaryLabel)
                .numberOfLines(0)
            gifStatusLabel
        }
        VStack(spacing: 4) {
            UIButton(configuration: .bordered().title("Pause"))
                .onTap { [weak self] in guard let self else { return }; setGIFPlaying(false) }
            UIButton(configuration: .bordered().title("Play"))
                .onTap { [weak self] in guard let self else { return }; setGIFPlaying(true) }
        }
    }
    .backgroundColor(.secondarySystemGroupedBackground)

    @UIViewBuilder
    override var mainView: UIView {
        VStack(spacing: 0) {
            gifBanner
            list
        }
        .setConstraints { $0.snap(to: $1.safeAreaLayoutGuide) }
    }

    override func setupView() {
        super.setupView()
        set(title: viewModel.title)
        backgroundColor(.systemGroupedBackground)
        // A continuously-animating GIF (CADisplayLink) keeps the run loop busy and
        // interferes with XCUITest's idle detection, slowing/flaking UI tests on this
        // screen. Skip the animation under UI test; the banner itself still renders.
        if !ProcessInfo.processInfo.arguments.contains("UI_TESTING") {
            gifImageView.loadGIF(named: "sample")
        }
        // Playback starts once the view is in a window, so the label reads it on appearance.
        onViewDidAppear { [weak self] _ in guard let self else { return }; renderGIFStatus() }

        let preloadButton = UIBarButtonItem(
            title: "Preload",
            style: .plain,
            target: self,
            action: #selector(preloadTapped)
        )
        let clearCacheButton = UIBarButtonItem(
            title: "Clear Cache",
            style: .plain,
            target: self,
            action: #selector(clearCacheTapped)
        )
        clearCacheButton.accessibilityIdentifier = "clearCacheButton"
        navigationItem.rightBarButtonItems = [clearCacheButton, preloadButton]
    }

    private func setGIFPlaying(_ isPlaying: Bool) {
        isPlaying ? gifImageView.startAnimating() : gifImageView.stopAnimating()
        renderGIFStatus()
    }

    private func renderGIFStatus() {
        gifStatusLabel.text("isPlayingGIF: \(gifImageView.isPlayingGIF)")
    }

    @objc private func clearCacheTapped() {
        Task { @MainActor in
            await viewModel.clearCache()
        }
    }

    @objc private func preloadTapped() {
        viewModel.preloadBatch()
    }
}
