//
//  AlertsViewModel.swift
//  DemoApp
//

import Common
import Observation

// MARK: - AlertsViewModelProtocol
@MainActor
protocol AlertsViewModelProtocol: ViewModel {
    var title: String { get }
    /// `true` while the simulated save runs.
    var isSaving: Bool { get }
    /// A decision this view model makes (the save failed), which the controller presents from `updateContent()`.
    var event: ViewEvent<AlertsViewModel.Event>? { get }
    /// Simulates a save that fails about 3 s later.
    func save()
}

// MARK: - AlertsViewModel
@Observable @MainActor
final class AlertsViewModel {
    enum Event { case saveFailed(message: String) }

    let title = "Alerts & Feedback"
    private(set) var isSaving = false
    private(set) var event: ViewEvent<Event>?
}

// MARK: - AlertsViewModelProtocol
extension AlertsViewModel: AlertsViewModelProtocol {
    func save() {
        guard !isSaving else { return }
        isSaving = true
        Task { @MainActor [weak self] in
            // Long enough to open the detents sheet before the failure arrives.
            try? await Task.sleep(for: .seconds(3))
            guard let self else { return }
            isSaving = false
            event = .init(.saveFailed(message: "The server didn't answer, so your changes weren't saved."))
        }
    }
}
