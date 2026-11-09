# Common

[![CI & Documentation](https://github.com/diegovilloutafredes/common/actions/workflows/ci.yml/badge.svg)](https://github.com/diegovilloutafredes/common/actions/workflows/ci.yml)

A foundational iOS library that lets you build complete, production-ready features in a fraction of the usual boilerplate. Write declarative UIKit screens, wire MVVM-C modules, load and cache images, persist data to Keychain or UserDefaults, authenticate with Face ID, and more — all through a consistent, composable API.

## Requirements

- iOS 17.0+
- Swift 5.9+
- Xcode 27.2+: the binary ships a Swift module interface produced by the release toolchain, and only the same or a newer compiler can read it
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (for local development)

## Installation

### Swift Package Manager

Add the dependency to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/diegovilloutafredes/common.git", from: "1.0.0")
]
```

Then add `"Common"` to the dependencies of any target that uses it:

```swift
.target(
    name: "YourTarget",
    dependencies: ["Common"]
)
```

Or in Xcode: **File → Add Package Dependencies…** and enter the repository URL.

> **Binary distribution:** Common ships as a prebuilt XCFramework (binary target compiled with `BUILD_LIBRARY_FOR_DISTRIBUTION=YES`). You get ABI-stable symbols and do not build from source. The resolved package resolves to the xcframework committed at the tagged version.

### Coding-agent skill

The repo ships an agent skill (`.claude/skills/common-framework/`, with the full guide linked under `references/`) that teaches a coding agent the framework's patterns. Install it as a plugin, pinned to the release you consume:

```
/plugin marketplace add diegovilloutafredes/common
/plugin install common-framework@common
```

Updates arrive with `/plugin marketplace update` when a new version is tagged. Teams can commit `extraKnownMarketplaces` + `enabledPlugins` in `.claude/settings.json` so every clone gets it. Without plugins, copy the two files into your repo at the tag you use:

```bash
V=v1.11.0; D=.claude/skills/common-framework; mkdir -p $D/references
curl -fsSL https://raw.githubusercontent.com/diegovilloutafredes/common/$V/.claude/skills/common-framework/SKILL.md -o $D/SKILL.md
curl -fsSL https://raw.githubusercontent.com/diegovilloutafredes/common/$V/COMMON_FRAMEWORK_GUIDE.md -o $D/references/COMMON_FRAMEWORK_GUIDE.md
```

> **Non-SPM consumers** (vendored frameworks, Carthage-style setups): `./fetch-common-xcframework.sh 1.5.0` downloads the `Common.xcframework` committed at that tag — the same artifact SPM resolves — so nothing in the chain depends on a mutable release asset.

---

## What you can build

| Capability | API surface |
|---|---|
| Declarative UIKit screens | `@UIViewBuilder`, `VStack`, `HStack`, fluent extensions |
| Custom font pipeline | `AppFontFamily`, `UIFont.register(fonts:)`, `.appFont(style:size:)` |
| Complete MVVM-C modules | `BaseCoordinator`, `BaseViewModelableViewController`, wireframe factory |
| Declarative form validation | `FieldsValidator`, cross-field `.matches`/`.differs`, built-in touched-state |
| Async HTTP networking | `AsyncBaseClient`, `Endpoint`, `HTTPService` |
| Remote image loading with two-tier cache | `UIImageView.loadImage(from:options:)`, `ImageLoader` |
| Typed Keychain / UserDefaults / file storage | `KeyValueStore`, `SingleRawValueKeyValueObjectStorage` |
| Face ID / Touch ID / passcode gate | `LocalAuthenticationManager` |
| Sign in with Apple | `AppleSignInButton`, `AppleLoginManager` |
| Collection lists with section headers/footers | `VList`, `HList`, `BaseCollectionViewableViewController`, `CollectionViewable` |
| Gated structured logging | `Logger.log(_:)` (ordered `KeyValuePairs`), `Logger.isRuntimeForceEnabled(_:)` |
| Feedback UI (toasts, snackbars, modals) | `Snackbar`, `Toast`, `CustomAlertWireframe` |
| Debounced input | `Debouncer.debounce(seconds:function:)` |
| AES-128/256 encryption (deprecated in 1.9.0) | `AES(key:iv:)` |
| 400+ UIKit, Foundation, and AVFoundation extensions | `Extensions/` |

---

## Usage

### Declarative UIKit layouts

Build entire screens with a SwiftUI-like DSL — no storyboards, no raw `NSLayoutConstraint`, no frames. `VStack` and `HStack` map directly to `UIStackView` with named parameters. The result builder handles optionals and conditionals natively.

```swift
final class ProfileViewController: BaseViewModelableViewController<ProfileViewModelProtocol> {

    private lazy var avatarView = UIImageView()
        .contentMode(.scaleAspectFill)
        .round(radius: 40)
        .set(width: 80).setRatio()

    private lazy var nameLabel = UILabel()
        .font(.boldSystemFont(ofSize: 22))
        .textColor(.label)

    private lazy var bioLabel = UILabel()
        .font(.systemFont(ofSize: 15))
        .textColor(.secondaryLabel)
        .numberOfLines()

    private lazy var followButton = UIButton(configuration: .filled()
        .attributedTitle(.init("Follow"))
        .baseBackgroundColor(.systemBlue)
        .baseForegroundColor(.white)
        .cornerStyle(.capsule)
    ).onTap { [weak self] in self?.viewModel.follow() }
     .setRatio(200 / 44)

    @UIViewBuilder override var mainView: UIView {
        VStack(alignment: .center, margins: .init(all: 24), spacing: 16) {
            avatarView
            nameLabel
            bioLabel
            followButton
        }
        .setConstraints { $0.snap(to: $1.safeAreaLayoutGuide) }
    }
}
```

**Container options:**

```swift
// Horizontal row, equally distributed
HStack(distribution: .fillEqually, spacing: 12) { button1; button2 }

// Card-style container
VStack(margins: .init(all: 16), spacing: 12) { titleLabel; bodyLabel }
    .backgroundColor(.secondarySystemBackground)
    .round(radius: 16)
    .shadow(color: .black.withAlphaComponent(0.12), offset: .init(width: 0, height: 4), opacity: 1, radius: 12)
```

**Common constraint helpers:**

```swift
// Fill safe area
.setConstraints { $0.snap(to: $1.safeAreaLayoutGuide) }

// Safe area top + extend to bottom edge (behind tab bar)
.setConstraints { $0.snapLeadTopTrail(to: $1.safeAreaLayoutGuide); $0.snapBottom(to: $1) }

// Push content up with keyboard
.setConstraints { $0.snapLeadTopTrail(to: $1.safeAreaLayoutGuide); $0.pinBottom(to: $1.keyboardLayoutGuide.topAnchor) }
```

---

### Custom fonts

Declare your families, register the font files at startup — no `UIAppFonts` Info.plist entry needed — and style text with `.appFont` everywhere. Font files just need to be bundle resources named after their PostScript names (`Montserrat-Bold.ttf`).

```swift
extension AppFontFamily {
    static let montserrat = AppFontFamily(rawValue: "montserrat")   // → "Montserrat-Bold", ...
}

// At startup (e.g. SceneDelegate):
UIFont.register(fonts: [.montserrat])
UIFont.setPrimaryFamily(.montserrat)

// Anywhere:
titleLabel.font(.appFont(style: .bold, size: 24))            // primary family
captionLabel.font(.appFont(.montserrat, size: 13))           // explicit family
```

Missing faces and unregistered families fall back to the system font at the matching weight (`.medium` → medium, `.extraBold` → heavy, `.italic` → italic).

---

### MVVM-C module wiring

Each feature is a self-contained module: a **Wireframe** factory wires the ViewModel and ViewController together, while the **Coordinator** owns navigation. Data flows one way: the ViewModel holds `@Observable` state and fires typed outputs through constructor-injected closures; it never references its controller or its coordinator. The ViewController renders the state in one `updateContent()` hook that the framework re-runs on change, and consumes one-shot effects there through a `ViewEvent` slot.

```swift
// 1. ViewModel — observable state, intents, outputs; no view, delegate or coordinator reference
import Observation   // UIKit does not re-export it

@MainActor
protocol ProfileViewModelProtocol: ViewModel, ViewLifecycleable {
    var name: String { get }
    var event: ViewEvent<ProfileViewModel.Event>? { get }
    func goBack()
    func editProfile()
}

@Observable @MainActor
final class ProfileViewModel {
    enum Requested { case goBack, editProfile, showFollowers }   // navigation the coordinator answers
    enum Event { case saved }                                     // modal effects the controller presents

    private(set) var name = ""
    private(set) var event: ViewEvent<Event>?
    @ObservationIgnored private let onRequested: Handler<Requested>

    init(onRequested: @escaping Handler<Requested>) {
        self.onRequested = onRequested
    }
}

extension ProfileViewModel: ProfileViewModelProtocol {
    func goBack() { onRequested(.goBack) }
    func editProfile() { onRequested(.editProfile) }
    func save() { event = .init(.saved) }        // fires once; the controller consumes it once
}
extension ProfileViewModel: ViewLifecycleable {}

// 2. Wireframe — creates the module; takes only the closures the module has
enum ProfileWireframe {
    @MainActor static func createModule(onRequested: @escaping Handler<ProfileViewModel.Requested>) -> UIViewController {
        ProfileViewController(viewModel: ProfileViewModel(onRequested: onRequested))
    }
}

// 3. Coordinator — navigation only
final class AppCoordinator: BaseCoordinator {
    override func start() {
        set(ProfileWireframe.createModule { [weak self] request in
            guard let self else { return }
            switch request {
            case .goBack:        pop()
            case .editProfile:   push(EditProfileWireframe.createModule())
            case .showFollowers: present(.overCurrent, viewController: FollowersWireframe.createModule())
            }
        })
    }
}

// 4. ViewController — one render point, re-run whenever a tracked read changes
final class ProfileViewController: BaseViewModelableViewController<ProfileViewModelProtocol> {
    private var eventCursor = ViewEventCursor()

    override func setupView() {
        super.setupView()
        addBackButton { [weak self] in self?.viewModel.goBack() }
    }

    override func updateContent() {
        super.updateContent()
        nameLabel.text(viewModel.name)
        if eventCursor.take(viewModel.event).isNotNil { Snackbar.show(.init(message: "Saved")) }
    }
}
```

Navigation methods available on any coordinator (via `Navigationable`):

```swift
set(vc)                                    // replace root
push(vc)                                   // push onto stack
pop()  /  pop(.toRoot)  /  pop(.to(vc))   // pop variants
present(.overCurrent, viewController: vc)  // modal
dismiss()                                  // dismiss modal
```

---

### Form validation

`FieldsValidator<Field>` validates form fields declaratively. Declare rules per field, feed values as the user types, and react to a recomputed state. Errors stay hidden until a field is touched, and cross-field rules like `.matches` resolve against another field's current value automatically.

```swift
enum Field { case email, password, confirmPassword }

let validator = FieldsValidator<Field>(
    rules: [
        .email:           [.notEmpty, .email],
        .password:        [.notEmpty, .minLength(8)],
        .confirmPassword: [.notEmpty, .matches(.password)]
    ],
    onChange: { [weak self] state in
        guard let self else { return }
        submitButton.isEnabled(state.isValid)        // overall validity
        for (field, fieldState) in state.fields {
            errorLabel(for: field).text(fieldState.message)   // nil clears
        }
    }
)

emailField.onEditingChanged { validator.set($0.text, on: .email) }
```

### Async networking

Subclass `AsyncBaseClient` and define your endpoint. Responses are decoded automatically; errors are typed.

```swift
// 1. Define the endpoint
enum UserEndpoint: Endpoint {
    case getUser(id: String)
    case updateBio(id: String, bio: String)

    var baseURL: URL { URL(string: "https://api.example.com")! }

    var path: String {
        switch self {
        case .getUser(let id):    return "/users/\(id)"
        case .updateBio(let id, _): return "/users/\(id)/bio"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .getUser:   return .get
        case .updateBio: return .patch
        }
    }

    var headers: HTTPHeaders? { ["Authorization": "Bearer \(token)"] }

    var parameters: Encodable? {
        switch self {
        case .updateBio(_, let bio): return ["bio": bio]
        default: return nil
        }
    }
}

// 2. Build the client
final class UserClient: AsyncBaseClient {
    func fetchUser(id: String) async throws -> User {
        try await request(UserEndpoint.getUser(id: id))
    }

    func updateBio(id: String, bio: String) async throws -> User {
        try await request(UserEndpoint.updateBio(id: id, bio: bio))
    }
}

// 3. Call from a @MainActor ViewModel — results land in observed state, failures fire a ViewEvent
func loadUser() async {
    do {
        user = try await UserClient().fetchUser(id: currentUserId)         // rendered by updateContent()
    } catch let error as NetworkError {
        event = .init(.failed(message: error.localizedDescription))       // consumed once by the controller
    }
}
```

---

### Remote image loading

`UIImageView.loadImage(from:options:)` handles the full lifecycle: L1 memory cache → L2 disk cache → network fetch. Concurrent requests for the same URL are automatically deduplicated. A `Task` is returned so you can cancel mid-flight.

```swift
// Simple load with a placeholder
avatarView.loadImage(
    from: user.avatarURL,
    options: ImageLoadOptions(
        placeholder: UIImage(systemName: "person.crop.circle"),
        failureImage: UIImage(systemName: "exclamationmark.triangle"),
        transition: .fade(0.25)
    )
)

// Force a fresh fetch, bypassing the cache
avatarView.loadImage(from: url, options: ImageLoadOptions(cachePolicy: .reloadIgnoringCache))

// Cancel the load when the cell is reused
override func prepareForReuse() {
    super.prepareForReuse()
    avatarView.cancelImageLoad()
}

// Preload a list of upcoming images at background priority
await ImageLoader.shared.preload(urls: nextPageURLs)

// Cancel all in-flight preloads (e.g. the user left the screen)
await ImageLoader.shared.cancelPreloads()
```

---

### Padded labels, pills, gradients & animated GIFs

`PaddingLabel` is a `UILabel` with configurable content insets (chips, tags, badges): the padding is reflected in its intrinsic size and wrapped multi-line text stays within the insets. With `setAsRoundedView()` and no radius it's a pill whose corners stay at half its height (`PillUILabel`, the earlier ready-made pill, is deprecated). `GradientView` is a `CAGradientLayer`-backed view whose colors re-resolve on dark/light flips. `GIFImageView` plays animated GIFs via ImageIO, decoding one frame at a time on a `CADisplayLink` (flat memory) and pausing off-screen; playback loops until `stopAnimating()` or an `image` assignment (loop-count metadata is not honored).

```swift
// A padded, rounded badge
PaddingLabel(padding: .init(all: 4))
    .text("NEW")
    .backgroundColor(.systemPink)
    .setAsRoundedView(radius: 4)

// A pill badge and a gradient
PaddingLabel(padding: .init(all: 8)).text("NEW").textColor(.white).backgroundColor(.black).setAsRoundedView()
GradientView().colors(startColor: .systemBlue, endColor: .systemTeal).horizontalMode()

// An animated GIF
let gif = GIFImageView()
gif.loadGIF(named: "spinner")          // "spinner.gif" in the main bundle
// or: gif.loadGIF(from: data)
```

---

### Typed storage

One unified interface for Keychain, UserDefaults, and file storage. Define a typed schema once and get `add`/`get`/`delete` for free.

```swift
// Keychain (secure) — wrap a single item type behind a clean API
struct TokenStorage: SingleRawValueKeyValueObjectStorage {
    var type: KeyValueStore.StoreType { .secure }
    enum Keys: String { case token }
    typealias Item = String

    func add(item: String) { add(item: (.token, item)) }
    func get() -> String? { get(using: .token) }
    func delete() { remove(using: .token) }
}

// Use it:
var auth = TokenStorage()
auth.add(item: receivedToken)
let stored: String? = auth.get()
auth.delete()

// UserDefaults — for user preferences
struct OnboardingStorage: SingleRawValueKeyValueObjectStorage {
    var type: KeyValueStore.StoreType { .notSecure(.userDefaults) }
    enum Keys: String { case hasSeenOnboarding }
    typealias Item = Bool

    func add(item: Bool) { add(item: (.hasSeenOnboarding, item)) }
    func get() -> Bool? { get(using: .hasSeenOnboarding) }
    func delete() { remove(using: .hasSeenOnboarding) }
}
```

Swap in `InMemoryKeyValueStorage` during tests — no disk side-effects, and `reset()` between cases:

```swift
final class TokenStorageTests: XCTestCase {
    var storage: InMemoryKeyValueStorage!

    override func setUp() {
        storage = InMemoryKeyValueStorage()
        // inject into the object under test
    }

    override func tearDown() {
        storage.reset()
    }
}
```

---

### Face ID / Touch ID authentication

`LocalAuthenticationManager` wraps `LAContext` with a clean callback API, adapts automatically to Face ID, Touch ID, Optic ID, or passcode, and evaluates against `.deviceOwnerAuthentication` (biometrics + passcode fallback).

```swift
@Observable @MainActor
final class LockScreenViewModel {
    enum Performed { case unlocked }
    enum Event { case passcodeEntry, failed }

    private(set) var event: ViewEvent<Event>?
    @ObservationIgnored private let onPerformed: Handler<Performed>
    @ObservationIgnored private let auth = LocalAuthenticationManager(reason: "Verify your identity to continue.")

    func unlock() {
        guard auth.canAuthenticate else {
            event = .init(.passcodeEntry)
            return
        }
        auth.authenticate { [weak self] success in
            // already dispatched to main thread
            success ? self?.onPerformed(.unlocked) : self?.event = .init(.failed)
        }
    }

    func authLabel() -> String {
        switch auth.localAuthenticationType {
        case .biometry(.faceId):  return "Unlock with Face ID"
        case .biometry(.touchId): return "Unlock with Touch ID"
        case .passcode:           return "Enter Passcode"
        case .none:               return "Authentication unavailable"
        default:                  return "Unlock"
        }
    }
}
```

---

### Sign in with Apple

`AppleSignInButton` is a `UIButton`-shaped wrapper around Apple's button (adaptive black/white by default, `.onTap` works). `AppleLoginManager` handles the full `ASAuthorizationController` flow and decodes the identity token JWT, returning credentials and the decoded payload in one callback.

```swift
// In the screen:
AppleSignInButton().onTap { [weak self] in self?.onAppleLoginRequested() }

final class LoginCoordinator: BaseCoordinator {
    // Must be retained for the duration of the flow
    private let appleLogin = AppleLoginManager()

    func startAppleLogin(from vc: UIViewController) {   // vc must be in a window
        appleLogin.performLogin(from: vc) { [weak self] result in
            switch result {
            case .success(let (credential, token)):
                let userId    = credential.user
                let email     = credential.email
                let givenName = credential.fullName?.givenName
                let sub       = token["sub"] as? String
                self?.finishLogin(userId: userId, email: email)

            case .failure(let error):   // ASAuthorizationError (.canceled, no entitlement) or AppleLoginError
                Snackbar.show(Snackbar.ViewModel(message: error.localizedDescription))
            }
        }
    }
}
```

---

### Feedback UI

**Snackbar** — slides in from the bottom, auto-dismisses:

```swift
Snackbar.show(Snackbar.ViewModel(message: "Profile updated successfully."))

// With an action button:
Snackbar.show(Snackbar.ViewModel(
    message: "Message sent.",
    actionTitle: "Undo",
    onAction: { self.undoSend() }
))
```

Only one snackbar shows at a time — a new `show` dismisses the previous one.
`onDismiss` always fires exactly once, even when no window is available to
present in. Only the visible card intercepts touches, and auto-dismiss keeps
counting while the user scrolls.

**Toast** — a brief pill above the bottom safe area:

```swift
Toast.present(with: "Copied to clipboard")

Toast.present(with: "Uploaded", duration: .short) { /* runs once the toast is gone */ }
```

A toast is purely informational: it never intercepts touches, a new `present`
replaces the one on screen instead of stacking, and the completion is always
delivered exactly once.

**Custom modal alert** — compose any content view and present it as a dismissible overlay. The closure fires when the backdrop or any dismiss-triggering control is tapped.

```swift
let alert = CustomAlertWireframe.createModule(
    VStack(alignment: .center, margins: .init(all: 24), spacing: 16) {
        UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
            .tintColor(.systemGreen).set(width: 56).setRatio()

        UILabel("Payment sent!")
            .font(.boldSystemFont(ofSize: 22)).textAlignment(.center)

        UILabel("Your transfer of $120 is on its way.")
            .font(.systemFont(ofSize: 15)).textColor(.secondaryLabel)
            .textAlignment(.center).numberOfLines()

        UIButton(configuration: .filled()
            .attributedTitle(.init("Done"))
            .baseBackgroundColor(.systemBlue)
            .cornerStyle(.capsule)
        ).onTap { [weak self] in self?.dismiss() }.setRatio(280 / 48)
    }
    .backgroundColor(.systemBackground).setAsRoundedView(radius: 20)
) { [weak self] in self?.dismiss() }

present(.overCurrent, viewController: alert)
```

---

### Debounced input

Prevent redundant network calls or heavy operations while a user is typing. `Debouncer` coalesces rapid calls into one, firing only after the quiet period.

```swift
// In a UITextFieldDelegate or onChange handler:
func searchFieldChanged(text: String) {
    Debouncer.debounce(from: #function, seconds: 0.35) { [weak self] in
        self?.viewModel.search(query: text)
    }
}
```

Multiple independent debouncers in the same caller — use `id:`:

```swift
Debouncer.debounce(from: #function, id: "username", seconds: 0.3) { self.validateUsername(text) }
Debouncer.debounce(from: #function, id: "email",    seconds: 0.3) { self.validateEmail(text) }
```

---

### AES encryption (deprecated)

> **Deprecated in 1.9.0.** `AES` is AES-CBC with a string key, an IV fixed per instance and no authentication. Use CryptoKit's `AES.GCM` with a `SymmetricKey` in new code. `AES` still works, with a deprecation warning, until the next major release. In a file that imports CryptoKit and Common, write `CryptoKit.AES` where a type is expected, as in `CryptoKit.AES.GCM.SealedBox`.

Encrypt and decrypt strings or raw `Data` with AES-128 or AES-256 in CBC mode (PKCS7 padding). Key must be exactly 16 or 32 characters; IV must be exactly 16 characters.

```swift
let aes = AES(key: "your-16-or-32-ch", iv: "your-16-char-iv!")

// Encrypt a string → Data
let encrypted: Data? = aes?.encrypt("sensitive data")

// Encrypt raw Data
let encryptedData: Data? = aes?.encrypt(someData)

// Decrypt back to string
if let encrypted,
   let decrypted = aes?.decrypt(encrypted),
   let text = String(data: decrypted, encoding: .utf8) {
    print(text) // "sensitive data"
}
```

---

## Local Development

The Xcode project is generated from `project.yml` using [XcodeGen](https://github.com/yonaskolb/XcodeGen) and is not committed to source control.

```bash
brew install xcodegen
xcodegen generate
open Common.xcodeproj
```

Re-run `xcodegen generate` (or `make generate`) whenever `project.yml` changes.

**Build commands:**

```bash
make generate             # Regenerate Common.xcodeproj
make ci                   # Full local pipeline: tests, the iOS 18 manual-mode lane, Release gates, DemoApp (Debug + Release), XCFramework
make build_xcframework    # Build Common.xcframework (device + simulator)
make patch                # Tag and release a patch version
make minor                # Tag and release a minor version
make major                # Tag and release a major version
```

---

## Demo App

The project includes a `DemoApp` target that showcases the library across 17 modules: Alerts, Auth (Face ID / Touch ID / Sign in with Apple), Camera, Components, Coordinator, Declarative UI, Extensions, Forms & TextFields, Home, Image Loading, Lists & Cells, Networking, Observation, Onboarding, Storage, Typography, and Utilities. Build and run the `DemoApp` scheme in Xcode to explore.

---

## Documentation

The codebase is fully documented with DocC comments. Generate HTML documentation with [Jazzy](https://github.com/realm/jazzy):

```bash
jazzy
```

Output is at `docs/index.html`. The CI workflow publishes the same output to GitHub Pages; while its automatic triggers are paused it runs on demand from the Actions tab (`workflow_dispatch`).

---

## Versioning

This project uses [Semantic Versioning](https://semver.org/). Use the release script from `main`:

```bash
./release.sh patch   # 1.2.3 → 1.2.4
./release.sh minor   # 1.2.3 → 1.3.0
./release.sh major   # 1.2.3 → 2.0.0
```

---

## License

See [LICENSE](LICENSE) for details.
