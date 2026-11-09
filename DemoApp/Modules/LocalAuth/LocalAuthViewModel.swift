//
//  LocalAuthViewModel.swift
//  DemoApp
//

import Common
import LocalAuthentication
import Observation

// MARK: - LocalAuthViewModelProtocol
@MainActor
protocol LocalAuthViewModelProtocol: ViewModel {
    var title: String { get }
    var authTypeDescription: String { get }
    var authIconName: String { get }
    var canAuthenticate: Bool { get }
    /// `nil` until the first attempt, then the last outcome.
    var authResult: Bool? { get }
    var isAuthenticating: Bool { get }
    var appleResultMessage: String? { get }
    func authenticate()
    /// The controller started Sign in with Apple, which it runs because the sheet presents from it.
    func appleLoginDidStart()
    /// The sign-in's outcome, handed over by the controller.
    func appleLoginDidFinish(with result: Result<AppleUser, Error>)
}

// MARK: - LocalAuthViewModelImpl
@Observable
@MainActor
final class LocalAuthViewModelImpl: LocalAuthViewModelProtocol {
    let title = "Auth"
    private(set) var authResult: Bool?
    private(set) var isAuthenticating = false
    private(set) var appleResultMessage: String?

    private let manager = LocalAuthenticationManager()

    var authTypeDescription: String {
        manager.localAuthenticationType.asString
    }

    var authIconName: String {
        switch manager.localAuthenticationType {
        case .biometry(let type):
            switch type {
            case .faceId: "faceid"
            case .touchId: "touchid"
            case .opticId: "opticid"
            @unknown default: "person.fill"
            }
        case .passcode: "lock.fill"
        case .none: "lock.slash.fill"
        @unknown default: "questionmark.circle"
        }
    }

    var canAuthenticate: Bool { manager.canAuthenticate }

    /// The async API: it returns when the user authenticates and throws an `LAError` that says why otherwise. This
    /// screen only shows whether it worked.
    func authenticate() {
        isAuthenticating = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await manager.authenticate()
                authResult = true
            } catch {
                authResult = false
            }
            isAuthenticating = false
        }
    }

    func appleLoginDidStart() {
        appleResultMessage = "Starting Sign in with Apple…"
    }

    func appleLoginDidFinish(with result: Result<AppleUser, Error>) {
        switch result {
        case .success(let user):
            appleResultMessage = "Signed in as \(user.id)"
        case .failure(let error):
            // Expected without a Sign in with Apple entitlement: the demo shows the real outcome instead of
            // pretending.
            appleResultMessage = "Apple sign-in failed: \(error.localizedDescription)"
        }
    }
}
