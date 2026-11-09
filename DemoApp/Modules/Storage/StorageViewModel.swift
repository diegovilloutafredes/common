//
//  StorageViewModel.swift
//  DemoApp
//

import Common
import Foundation
import Observation

// MARK: - StorageItem
struct StorageItem: Storable {
    let value: String
    let timestamp: Date
}

// MARK: - StorageViewModelProtocol
@MainActor
protocol StorageViewModelProtocol: ViewModel {
    var title: String { get }
    /// What each backend currently holds (absent = empty). Refreshed by every operation.
    var stored: [StorageViewModel.Backend: StorageItem] { get }
    var directSecret: String? { get }
    /// The outcome of the last operation; the controller consumes the slot with a `ViewEventCursor`.
    var event: ViewEvent<StorageViewModel.Event>? { get }
    func save(type: StorageViewModel.Backend)
    func read(type: StorageViewModel.Backend)
    func delete(type: StorageViewModel.Backend)
    func saveDirectSecret()
    func readDirectSecret()
    func deleteDirectSecret()
}

// MARK: - DemoItemStorage
/// Typed enum-key storage over the backing store of the caller's choice:
/// the `SingleRawValueKeyValueObjectStorage` pattern from the framework guide.
private struct DemoItemStorage: SingleRawValueKeyValueObjectStorage {
    let type: KeyValueStore.StoreType

    enum Keys: String { case item = "demo_item" }

    func add(item: StorageItem) { add(item: (.item, item)) }
    func get() -> StorageItem? { get(using: .item) }
    func delete() { remove(using: .item) }
}

// MARK: - StorageViewModel
@Observable
@MainActor
final class StorageViewModel: StorageViewModelProtocol {
    /// The backends the screen saves to, reads from and deletes from.
    enum Backend: String, CaseIterable {
        case userDefaults
        case file
        case keychain
        case inMemory

        var title: String {
            switch self {
            case .userDefaults: "UserDefaults"
            case .file: "FileStorage"
            case .keychain: "Keychain"
            case .inMemory: "InMemory"
            }
        }

        var description: String {
            switch self {
            case .userDefaults: "Best for app preferences and settings. Not encrypted."
            case .file: "Best for documents, cached data, and large payloads."
            case .keychain: "Best for passwords, tokens, and sensitive credentials. Encrypted. This store uses .secure(accessibility: .afterFirstUnlock), so a background task can read it once the device has been unlocked."
            case .inMemory: "Best for tests and previews. Cleared when the app terminates."
            }
        }

        var exampleValue: String {
            switch self {
            case .userDefaults: "dark_mode: true"
            case .file: "profile_cache.json"
            case .keychain: "eyJhbGciOiJIUzI1NiJ9..."
            case .inMemory: "session_state: onboarding"
            }
        }

        var iconName: String {
            switch self {
            case .userDefaults: "gearshape.fill"
            case .file: "doc.fill"
            case .keychain: "lock.shield.fill"
            case .inMemory: "memorychip"
            }
        }

        var color: UIColor {
            switch self {
            case .userDefaults: .systemBlue
            case .file: .systemGreen
            case .keychain: .systemPurple
            case .inMemory: .systemOrange
            }
        }
    }

    /// The outcome of the last operation; the controller shows it in a snackbar.
    enum Event {
        case saved(Backend)
        case read(Backend, StorageItem?)
        case deleted(Backend)
        case directSaved(String)
        case directRead(String?)
        case directDeleted
    }

    let title = "Storage"
    /// Observed on purpose: a four-key snapshot the hook renders into four labels, not a list behind a revision.
    private(set) var stored: [StorageViewModel.Backend: StorageItem] = [:]
    private(set) var directSecret: String?
    private(set) var event: ViewEvent<StorageViewModel.Event>?

    // The in-memory backend is a live object, not a rebuildable value: hold one
    // instance so save/read hit the same store. This is InMemoryKeyValueStorage's
    // documented use: KeyValueStore(keyValueStorage:) with a test/preview backend.
    private let inMemoryStore = KeyValueStore(keyValueStorage: InMemoryKeyValueStorage())
    private let inMemoryKey = "demo_item"
    private let directKey = "demo_direct_secret"

    init() {
        StorageViewModel.Backend.allCases.forEach { refresh(type: $0) }
        refreshDirect()
    }

    private func storage(for type: StorageViewModel.Backend) -> DemoItemStorage? {
        switch type {
        case .userDefaults: .init(type: .notSecure(.userDefaults))
        case .file: .init(type: .notSecure(.files))
        case .keychain: .init(type: .secure(accessibility: .afterFirstUnlock))
        case .inMemory: nil // lives in inMemoryStore
        }
    }

    func save(type: StorageViewModel.Backend) {
        let item = StorageItem(value: type.exampleValue, timestamp: .now)
        if let storage = storage(for: type) {
            storage.add(item: item)
        } else {
            inMemoryStore.add(item: (inMemoryKey, item))
        }
        refresh(type: type)
        event = .init(.saved(type))
    }

    func read(type: StorageViewModel.Backend) {
        refresh(type: type)
        event = .init(.read(type, stored[type]))
    }

    func delete(type: StorageViewModel.Backend) {
        if let storage = storage(for: type) {
            storage.delete()
        } else {
            inMemoryStore.remove(using: inMemoryKey)
        }
        refresh(type: type)
        event = .init(.deleted(type))
    }

    /// Re-reads one backend into the observable snapshot.
    private func refresh(type: StorageViewModel.Backend) {
        let item: StorageItem? = storage(for: type).map { $0.get() } ?? inMemoryStore.get(using: inMemoryKey)
        stored[type] = item
    }
}

// MARK: - Direct KeychainWrapper (low-level API)
extension StorageViewModel {
    func saveDirectSecret() {
        let secret = String.random(length: 12)
        KeychainWrapper.standard.set(secret, forKey: directKey)
        refreshDirect()
        event = .init(.directSaved(secret))
    }

    func readDirectSecret() {
        refreshDirect()
        event = .init(.directRead(directSecret))
    }

    func deleteDirectSecret() {
        KeychainWrapper.standard.removeObject(forKey: directKey)
        refreshDirect()
        event = .init(.directDeleted)
    }

    private func refreshDirect() {
        directSecret = KeychainWrapper.standard.string(forKey: directKey)
    }
}
