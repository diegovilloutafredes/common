//
//  NetworkingViewController.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - PostCellViewModelProtocol
protocol PostCellViewModelProtocol: ViewModel {
    var title: String { get }
    var body: String { get }
}

// MARK: - PostCellViewModel
final class PostCellViewModel: PostCellViewModelProtocol {
    let title: String
    let body: String
    init(title: String, body: String) {
        self.title = title
        self.body = body
    }
}

// MARK: - PostCell
final class PostCell: BaseViewModelableCell<PostCellViewModelProtocol> {
    private lazy var titleLabel = UILabel()
        .font(.boldSystemFont(ofSize: 14))
        .numberOfLines(1)
        .textColor(.label)

    private lazy var bodyLabel = UILabel()
        .font(.systemFont(ofSize: 12))
        .numberOfLines(2)
        .textColor(.secondaryLabel)

    @UIViewBuilder override var mainView: UIView {
        VStack(margins: .init(top: 4, left: 16, bottom: 4, right: 16)) {
            VStack(
                margins: .init(top: 12, left: 14, bottom: 12, right: 14),
                spacing: 4
            ) {
                titleLabel
                bodyLabel
            }
            .backgroundColor(.secondarySystemBackground)
            .round(radius: 10)
        }
        .setConstraints { $0.snap(to: $1) }
    }

    override func setupCell() {
        super.setupCell()
        backgroundColor(.clear)
    }

    /// A nil model renders as empty text, so a recycled cell doesn't keep showing the previous post.
    override func updateContent() {
        titleLabel.text(viewModel?.title)
        bodyLabel.text(viewModel?.body)
    }
}

// MARK: - NetworkingViewController
final class NetworkingViewController: BaseCollectionViewableViewController<NetworkingViewModelProtocol> {
    private lazy var list = VList(dataSource: self, delegate: self)
        .register(PostCell.self)

    private lazy var statusLabel = UILabel()
        .font(.systemFont(ofSize: 13))
        .textColor(.secondaryLabel)
        .numberOfLines(0)
        .textAlignment(.center)

    private lazy var modeSegment = UISegmentedControl(items: ["Callback", "Async"])
        .selectSegment(at: 0)
        .onValueChanged { [weak self] index in
            guard let self else { return }
            viewModel.setMode(index == 0 ? .callback : .async)
        }

    private lazy var fetchButton = UIButton(
        configuration: .filled()
            .title("Fetch Posts")
            .baseBackgroundColor(.systemBlue)
            .cornerStyle(.capsule)
            .image(.init(systemName: "arrow.clockwise"))
            .imagePadding(6)
    )
    .onTap { [weak self] in guard let self else { return }; viewModel.loadPosts() }
    .setConstraints { $0.set(height: 44) }

    private lazy var createButton = UIButton(
        configuration: .filled()
            .title("Create")
            .baseBackgroundColor(.systemGreen)
            .cornerStyle(.capsule)
            .image(.init(systemName: "plus"))
            .imagePadding(6)
    )
    .onTap { [weak self] in guard let self else { return }; viewModel.createPost() }
    .setConstraints { $0.set(height: 44) }

    private lazy var deleteButton = UIButton(
        configuration: .filled()
            .title("Delete")
            .baseBackgroundColor(.systemRed)
            .cornerStyle(.capsule)
            .image(.init(systemName: "trash"))
            .imagePadding(6)
    )
    .onTap { [weak self] in guard let self else { return }; viewModel.deletePost() }
    .setConstraints { $0.set(height: 44) }

    private lazy var uploadButton = UIButton(
        configuration: .filled()
            .title("Upload")
            .baseBackgroundColor(.systemOrange)
            .cornerStyle(.capsule)
            .image(.init(systemName: "square.and.arrow.up"))
            .imagePadding(6)
    )
    .onTap { [weak self] in guard let self else { return }
        viewModel.uploadImage(Self.makeDemoPNGData())
    }
    .setConstraints { $0.set(height: 44) }

    /// Acts on each `viewModel.event` once, however many times the hook re-runs.
    private var eventCursor = ViewEventCursor()

    @UIViewBuilder
    override var mainView: UIView {
        VStack {
            VStack(
                margins: .init(top: 12, left: 16, bottom: 12, right: 16),
                spacing: 8
            ) {
                UILabel()
                    .text("GET, POST and DELETE /posts · multipart /post: JSONPlaceholder & httpbin")
                    .font(.monospacedSystemFont(ofSize: 12, weight: .medium))
                    .textColor(.tertiaryLabel)
                    .textAlignment(.center)
                modeSegment
                fetchButton
                HStack(distribution: .fillEqually, spacing: 8) {
                    createButton
                    deleteButton
                    uploadButton
                }
                statusLabel
            }
            list
        }.setConstraints { $0.snap(to: $1.safeAreaLayoutGuide) }
    }

    /// A tiny generated PNG so the multipart demo has real bytes to send.
    private static func makeDemoPNGData() -> Data {
        UIGraphicsImageRenderer(size: .init(width: 8, height: 8)).image { context in
            UIColor.systemOrange.setFill()
            context.fill(.init(x: 0, y: 0, width: 8, height: 8))
        }.pngData() ?? .init()
    }

    override func setupView() {
        super.setupView()
        set(title: viewModel.title)
        view.backgroundColor(.systemBackground)
    }

    /// Every read below is tracked: `statusText` and `isLoading` changes re-run this method.
    /// `super` reloads the list only when the view model's revision moves (`RevisionTrackable`),
    /// so status-only changes never reload.
    override func updateContent() {
        super.updateContent()
        statusLabel.text(viewModel.statusText)
        setActivityIndicator(visible: viewModel.isLoading)   // idempotent: safe on every pass
        if let event = eventCursor.take(viewModel.event) {
            switch event {
            case .failed(let message): Snackbar.show(.init(message: "Error: \(message)"))
            }
        }
    }
}
