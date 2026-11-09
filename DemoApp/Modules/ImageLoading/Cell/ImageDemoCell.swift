//
//  ImageDemoCell.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - ImageDemoCellViewModelProtocol

protocol ImageDemoCellViewModelProtocol: ViewModel {
    var imageURL: URL { get }
    var title: String { get }
    var subtitle: String { get }
    var badge: String? { get }
    var badgeColor: UIColor { get }
    var options: ImageLoadOptions { get }
}

final class ImageDemoCellViewModel: ImageDemoCellViewModelProtocol {
    let imageURL: URL
    let title: String
    let subtitle: String
    let badge: String?
    let badgeColor: UIColor
    let options: ImageLoadOptions

    init(
        imageURL: URL,
        title: String,
        subtitle: String,
        badge: String? = nil,
        badgeColor: UIColor = .systemBlue,
        options: ImageLoadOptions = .default
    ) {
        self.imageURL = imageURL
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.badgeColor = badgeColor
        self.options = options
    }
}

// MARK: - ImageDemoCell

final class ImageDemoCell: BaseViewModelableCell<ImageDemoCellViewModelProtocol> {

    private lazy var thumbView = UIImageView()
        .contentMode(.scaleAspectFill)
        .setAsRoundedView(radius: 8)
        .backgroundColor(.secondarySystemFill)
        .setConstraints { $0.set(width: 72); $0.set(height: 72) }

    /// A pill: its padding is part of its size, so the text needs no padding spaces, and its corners stay at half
    /// its height.
    private lazy var badgeLabel = PaddingLabel(padding: .init(horizontal: 6, vertical: 2))
        .font(.boldSystemFont(ofSize: 9))
        .textAlignment(.center)
        .textColor(.white)
        .setAsRoundedView()

    private lazy var titleLabel = UILabel()
        .font(.boldSystemFont(ofSize: 14))
        .textColor(.label)

    private lazy var subtitleLabel = UILabel()
        .font(.systemFont(ofSize: 11))
        .textColor(.secondaryLabel)
        .numberOfLines(2)

    /// The URL currently loading/shown. `updateContent()` may run more than once per
    /// assignment, and `loadImage` cancels-and-restarts on every call, so only re-issue
    /// the load when the bound URL actually changed.
    private var loadedURL: URL?

    @UIViewBuilder
    override var mainView: UIView {
        HStack(
            alignment: .center,
            margins: .init(top: 10, left: 16, bottom: 10, right: 16),
            spacing: 12
        ) {
            thumbView
            VStack(spacing: 4) {
                titleLabel
                subtitleLabel
            }
            badgeLabel
        }
        .backgroundColor(.systemBackground)
        .setConstraints { $0.snap(to: $1) }
    }

    override func setupCell() {
        super.setupCell()
        backgroundColor(.clear)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        loadedURL = nil
    }

    /// A nil model renders as an empty row: no text, no badge and no image, so a recycled cell doesn't keep the
    /// previous item.
    override func updateContent() {
        titleLabel.text(viewModel?.title)
        subtitleLabel.text(viewModel?.subtitle)

        let badge = viewModel?.badge
        badgeLabel.text(badge).backgroundColor(viewModel?.badgeColor).isHidden(badge.isNil)

        guard let imageURL = viewModel?.imageURL else {
            thumbView.cancelImageLoad()
            thumbView.image = nil
            loadedURL = nil
            return
        }
        guard loadedURL != imageURL else { return }
        loadedURL = imageURL
        thumbView.loadImage(from: imageURL, options: viewModel?.options ?? .default)
    }
}
