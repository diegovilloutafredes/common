//
//  FormsViewModel.swift
//  DemoApp
//

import Common
import Observation

// MARK: - FormsViewModelProtocol
@MainActor
protocol FormsViewModelProtocol: ViewModel {
    var title: String { get }
    /// `nil` until the first keystroke; then the validator's latest state.
    var validation: FieldsValidator<FormsViewModel.Field>.State? { get }
    /// The one-shot submission confirmation; validation itself is state.
    var event: ViewEvent<FormsViewModel.Event>? { get }
    /// Keeps the field's value and validates it.
    func validate(field: FormsViewModel.Field, value: String?)
    /// Submits the values this view model holds, once every field is valid.
    func submit()
}

// MARK: - FormsViewModel
@Observable
@MainActor
final class FormsViewModel {
    enum Field: String {
        case name
        case email
        case password
        case confirmPassword
        case dni
    }

    enum Event { case submitted(message: String) }

    let title = "Forms & TextFields"
    private(set) var validation: FieldsValidator<Field>.State?
    private(set) var event: ViewEvent<Event>?

    /// The values as typed, kept for the submission. Nothing renders them, so they aren't observed.
    @ObservationIgnored private var values: [Field: String] = [:]

    // Validation is delegated to Common's FieldsValidator: it applies the rules and tracks touched-state, and its
    // onChange publishes the new state. The values above are kept only for the submission.
    @ObservationIgnored private lazy var validator = FieldsValidator<Field>(
        rules: [
            .name: [.notEmpty, .minLength(2)],
            .email: [.notEmpty, .email],
            .password: [.notEmpty, .minLength(6)],
            .confirmPassword: [.notEmpty, .matches(.password)],
            .dni: [.rut]
        ],
        message: { field, rule in
            switch (field, rule) {
            case (.name, .minLength):          "Name must be at least 2 characters"
            case (.email, .email):             "Enter a valid email address"
            case (.password, .minLength):      "Password must be at least 6 characters"
            case (.confirmPassword, .matches): "Passwords must match"
            case (.dni, .rut):                 "Enter a valid RUT, like 11.111.111-1"
            default:                           rule.defaultMessage
            }
        },
        onChange: { [weak self] state in guard let self else { return }; validation = state }
    )
}

// MARK: - FormsViewModelProtocol
extension FormsViewModel: FormsViewModelProtocol {
    func validate(field: Field, value: String?) {
        values[field] = value
        validator.set(value, on: field)
    }

    /// Touching every field shows each failing field's message; only a valid form submits.
    func submit() {
        validator.touchAll()
        guard validator.state.isValid else { return }
        event = .init(.submitted(message: "Form submitted: \(values[.name, default: .empty]) (\(values[.email, default: .empty]))"))
    }
}
