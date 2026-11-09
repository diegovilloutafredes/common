//
//  CameraViewController.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - CameraViewController
final class CameraViewController: BaseViewModelableViewController<CameraViewModelProtocol> {

    private lazy var previewView = PreviewView()
        .videoGravity(.resizeAspectFill)
        .with {
            $0.backgroundColor = .black
            $0.accessibilityIdentifier = "cameraPreview"
        }
        .round(radius: 12)
        .setConstraints { $0.set(height: 260) }

    /// The camera belongs here, beside the preview it draws into (guide §18), and reports to the view model through
    /// intents. Lazy, so opening the screen touches no capture stack and asks for no permission.
    private lazy var camera = CameraManager(
        onSampleBufferHandler: { [weak self] _ in
            Task { @MainActor [weak self] in self?.viewModel.frameDidArrive() }
        }
    )

    private lazy var authStatusLabel = UILabel()
        .font(.systemFont(ofSize: 13))
        .textColor(.secondaryLabel)
        .numberOfLines(0)
        .textAlignment(.center)

    private lazy var frameLabel = UILabel()
        .font(.systemFont(ofSize: 12))
        .textColor(.tertiaryLabel)
        .numberOfLines(0)
        .textAlignment(.center)

    private lazy var startStopButton = UIButton(
        configuration: .filled()
            .with {
                $0.title = "Start Camera"
                $0.baseBackgroundColor = .systemBlue
                $0.cornerStyle = .capsule
                $0.image = .init(systemName: "camera")
                $0.imagePadding = 8
            }
    )
    .onTap { [weak self] in self?.toggleCamera() }
    .setConstraints { $0.set(height: 50) }

    private lazy var zoomSegment = UISegmentedControl(items: ["1x", "2x"])
        .selectSegment(at: 0)
        .onValueChanged { [weak self] index in
            self?.camera.set(zoomFactor: index == 0 ? 1 : 2)
        }

    private lazy var torchButton = UIButton(
        configuration: .borderless()
            .with {
                $0.title = "Toggle Torch"
                $0.image = .init(systemName: "flashlight.on.fill")
                $0.imagePadding = 6
            }
    )
    .onTap { [weak self] in self?.camera.toggleTorch() }

    @UIViewBuilder
    override var mainView: UIView {
        UIScrollView {
            VStack(
                margins: .init(top: 24, left: 16, bottom: 32, right: 16),
                spacing: 16
            ) {
                UILabel()
                    .text("CameraManager + PreviewView + CameraAuthorizationManager")
                    .font(.monospacedSystemFont(ofSize: 12, weight: .medium))
                    .textColor(.tertiaryLabel)
                    .numberOfLines(0)
                    .textAlignment(.center)
                previewView
                authStatusLabel
                startStopButton
                zoomSegment
                torchButton
                frameLabel
            }.setConstraints {
                $0.snap(to: $1)
                $0.setWidth(to: $1.widthAnchor)
            }
        }.setConstraints { $0.snap(to: $1.safeAreaLayoutGuide) }
    }

    override func setupView() {
        super.setupView()
        title = viewModel.title
        view.backgroundColor(.systemBackground)
        // Leaving the screen stops the session whatever its state, so one that is still starting stops too. Start
        // stays user-initiated, so opening the screen never asks for camera access.
        onViewWillDisappear { [weak self] _ in self?.stopCamera() }
    }

    override func updateContent() {
        super.updateContent()
        let isRunning = viewModel.isRunning
        authStatusLabel.text(viewModel.authStatusDescription)
        startStopButton.configuration?.title = isRunning ? "Stop Camera" : "Start Camera"
        startStopButton.configuration?.baseBackgroundColor = isRunning ? .systemRed : .systemBlue
        let frames = viewModel.displayedFrameCount
        frameLabel.text(frames > .zero
            ? "Streaming — ~\(frames) frames received"
            : "No frames yet — the Simulator has no capture device, so the preview stays empty there. On a device, frames stream after Start.")
    }
}

// MARK: - Session
private extension CameraViewController {
    func toggleCamera() {
        viewModel.isRunning ? stopCamera() : startCamera()
    }

    func startCamera() {
        viewModel.sessionWillStart()
        camera.begin(previewView) { [weak self] status in self?.viewModel.sessionDidStart(status: status) }
    }

    func stopCamera() {
        camera.finish()
        viewModel.sessionDidStop()
    }
}
