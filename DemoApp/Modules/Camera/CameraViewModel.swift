//
//  CameraViewModel.swift
//  DemoApp
//

import Common
import Foundation
import Observation

// MARK: - CameraViewModelProtocol
/// The session's state. The controller owns the camera and its preview, and reports what happens through these
/// intents, so none of them takes a view.
@MainActor
protocol CameraViewModelProtocol: ViewModel {
    var title: String { get }
    var authStatusDescription: String { get }
    var isRunning: Bool { get }
    /// Throttled frame counter (one update per ~30 frames) so the label stays readable and
    /// the content hook is not re-run 60 times a second.
    var displayedFrameCount: Int { get }
    /// The controller asked the camera to start: the frame count starts over.
    func sessionWillStart()
    /// The camera answered the start with this authorization status.
    func sessionDidStart(status: AuthorizationStatus)
    /// The controller stopped the camera.
    func sessionDidStop()
    /// A frame arrived. The controller calls it on the main actor.
    func frameDidArrive()
}

// MARK: - CameraViewModelImpl
@Observable
@MainActor
final class CameraViewModelImpl: CameraViewModelProtocol {
    let title = "Camera"
    private(set) var isRunning = false
    private(set) var displayedFrameCount: Int = .zero

    /// Raw counter, ignored so every frame does not invalidate the screen.
    @ObservationIgnored private var frameCount = 0

    var authStatusDescription: String {
        switch CameraAuthorizationManager.currentStatus {
        case .authorized: "Camera access: authorized"
        case .denied: "Camera access: denied — enable it in Settings"
        case .notDetermined: "Camera access: not requested yet — Start will ask"
        @unknown default: "Camera access: unknown"
        }
    }

    func sessionWillStart() {
        frameCount = 0
        displayedFrameCount = .zero
    }

    func sessionDidStart(status: AuthorizationStatus) { isRunning = status == .authorized }

    func sessionDidStop() { isRunning = false }

    func frameDidArrive() {
        frameCount += 1
        // Throttle BEFORE the observable write: every changed value notifies, and this one changes every frame.
        if frameCount % 30 == 1 { displayedFrameCount = frameCount }
    }
}
