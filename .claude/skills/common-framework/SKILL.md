---
name: common-framework
description: Use when building, reviewing, refactoring, or debugging Swift code that imports the Common iOS framework (UIKit, MVVM-C) — BaseViewModelableViewController, BaseCoordinator, wireframes, VStack/HStack with @UIViewBuilder, VList + CollectionViewable, ViewEvent/onRequested, Endpoint/AsyncBaseClient, KeyValueStore, FieldsValidator. Not for UIKit apps that don't link Common.
---

<!-- synced-with: COMMON_FRAMEWORK_GUIDE.md @ 69964bf (2026-11-09).
     If the guide changed since that commit, re-diff this skill against it. -->

# Common Framework — Quick Reference

This skill gives an AI everything needed to correctly use the **Common iOS framework** (UIKit + MVVM-C). Invoke before building any screen or API domain using Common.

## When this skill isn't enough → the guide

`references/COMMON_FRAMEWORK_GUIDE.md` (next to this file; a link to the framework's guide) is the deep reference. Escalate instead of inventing an API:

| Need | Guide section |
|---|---|
| async/await networking, upload, override points | §10 |
| custom alerts / `CustomAlertWireframe` | §8 + Appendix A |
| image loading options, cache policy, preloading | §17 |
| child-flow lifecycle, pop cascades, sheets | §7 |
| storage variants (collection, dynamic keys, injection) | §11 |
| environments | §16 |
| system managers (camera, biometrics, permissions, Apple login) | §18 |
| house style for framework-side code | §19 |

---

## Architecture Mental Model

```
Coordinator  → navigation only: builds modules through wireframes, answers `onRequested`, reacts to `onPerformed`, starts child coordinators
Wireframe    → enum factory: createModule(onRequested:onPerformed:) -> UIViewController  (no state, no logic, no back-reference wiring)
ViewModel    → @Observable @MainActor; tracked state + intents + UseCase conformances + `onRequested`/`onPerformed` closures; NO view, delegate or coordinator reference
ViewController → BaseViewModelableViewController subclass, builds UI via @UIViewBuilder mainView, renders VM state in updateContent(), consumes ViewEvents there
View / Cell  → BaseView / BaseViewModelableCell, same mainView pattern
```

Communication directions (strict, one way):
- VC → ViewModel: method calls (intents) and the `ViewLifecycleable` hooks
- ViewModel → VC, state: `@Observable` properties on the VM; the VC reads them in `updateContent()` and the framework re-runs it on change (guide §5 *Observation-driven updates*). `@Observable` needs **iOS 17 or later**, which is also Common's minimum, so the contract is available to every app that links it
- ViewModel → VC, one-shot effects (snackbar, alert, "submitted"): a `ViewEvent<Event>?` slot on the VM, taken once by the VC's `ViewEventCursor` (one per slot) with `take(_:ifAble:)` inside `updateContent()`: still observed state, no view protocol
- ViewModel → Coordinator: `onRequested` (navigation to answer, fires many times) and `onPerformed` (results, once per unit of work) — constructor-injected closures over enums nested in the VM; declare only the channels the module has
- Coordinator → ViewModel, an answer: a request that needs one carries a `reply` closure as its last associated value; the coordinator calls it at most once and never for an abandoned flow, and the VM never waits on it (convention 2 under *Interim Conventions*)
- Coordinator navigates: `push`, `pop`, `set`, `present` — VCs never navigate directly; the VC reaches the closures only through VM intents (`viewModel.goBack()`)
- Measurements (list width) are handed in by the framework (`availableSize`), never read from a view
- Events vs requests: a modal effect **over this screen** (alert, snackbar, toast) that the ViewModel decides on is a `ViewEvent` the VC presents; a control whose only job is to show one (a button that shows a toast) presents it from its handler, with no ViewModel round trip; anything that **starts a module or flow** (push, sheet built by a wireframe, child coordinator) is `onRequested`
- Use cases conform on the ViewModel. A coordinator conforms only for an app-level flow no screen owns (logout); VCs never

---

## Canonical Templates

### New Screen (VC + VM + Wireframe)

```swift
// FooWireframe.swift — always enum, never struct/class; takes only the output closures the module has
enum FooWireframe {
    @MainActor static func createModule(
        onRequested: @escaping Handler<FooViewModel.Requested>,
        onPerformed: @escaping Handler<FooViewModel.Performed>
    ) -> UIViewController {
        FooViewController(viewModel: FooViewModel(onRequested: onRequested, onPerformed: onPerformed))
    }
}

// FooViewModel.swift — @MainActor: ViewLifecycleable, CollectionViewable and FieldsValidator are main-actor bound
import Observation                                   // UIKit does not re-export it

@MainActor
protocol FooViewModelProtocol: ViewModel, ViewLifecycleable {   // ViewLifecycleable: implement only the hooks you need
    var statusText: String { get }                   // state the VC renders
    var event: ViewEvent<FooViewModel.Event>? { get } // one-shot effects the VC consumes
    func goBack()
    func openDetail()
    func refresh()
    func save()
}

@Observable @MainActor
final class FooViewModel {
    enum Requested { case goBack, detail }           // navigation the coordinator answers (many times)
    enum Performed { case done }                     // results the coordinator reacts to (once per unit of work)
    enum Event { case refreshed }                    // modal effects over this screen

    private(set) var statusText = ""                 // tracked: any change re-runs the VC's updateContent()
    private(set) var event: ViewEvent<Event>?        // tracked: a fresh value per firing
    @ObservationIgnored private let onRequested: Handler<Requested>   // closures are never tracked
    @ObservationIgnored private let onPerformed: Handler<Performed>

    init(onRequested: @escaping Handler<Requested>, onPerformed: @escaping Handler<Performed>) {
        self.onRequested = onRequested
        self.onPerformed = onPerformed
    }
}

extension FooViewModel: FooViewModelProtocol {
    func goBack() { onRequested(.goBack) }           // the VC's back button calls this intent
    func openDetail() { onRequested(.detail) }
    func refresh() {
        statusText = "Updated"                       // mutate state; no view call needed
        event = .init(.refreshed)                    // fire an effect; consumed once by the VC
    }
    func save() { onPerformed(.done) }               // the unit of work is complete
}

// FooViewController.swift — no view protocol: the VC pulls state from the VM and consumes its events.
// NO view, delegate or coordinator reference lives on the VM.
final class FooViewController: BaseViewModelableViewController<FooViewModelProtocol> {
    private lazy var titleLabel = UILabel("Title")
        .font(.appFont(style: .bold, size: 24))
        .textColor(.black)
        .numberOfLines()

    /// Acts on each `viewModel.event` once, however many times the hook re-runs.
    private var eventCursor = ViewEventCursor()

    @UIViewBuilder override var mainView: UIView {
        VStack(margins: .init(top: 16, left: 16, bottom: 16, right: 16), spacing: 16) {
            titleLabel
        }.setConstraints { $0.snap(to: $1.safeAreaLayoutGuide) }
    }

    override func setupView() {
        super.setupView()
        backgroundColor(.white)
        set(title: "Foo")
        addBackButton { [weak self] in self?.viewModel.goBack() }   // VC → VM intent → onRequested
    }

    // Single render point: runs after viewDidLoad and again whenever a tracked read changes. Keep it idempotent.
    override func updateContent() {
        super.updateContent()
        titleLabel.text(viewModel.statusText)
        if let event = eventCursor.take(viewModel.event) {
            switch event {
            case .refreshed: Snackbar.show(.init(message: "Refreshed"))
            }
        }
    }
    // No initializer here: init(viewModel:) is inherited from the base class.
    // Declaring init?(coder:) (or any init) removes that inheritance and fails to compile.
    // Never add closures to this subclass — they belong on the ViewModel.
}
```

> **Scale the pattern to the screen.** The full VC + VM + Wireframe set above is the template for stateful screens. Simple static screens skip the Wireframe and the ViewModel: a `BaseViewController` subclass takes the same `onRequested` / `onPerformed` closures (over nested `Requested` / `Performed` enums) in its `init` and the coordinator wires them directly. Use the full set when there's real view-model state to hold; don't add empty ceremony for a static screen.
>
> **`Requested` vs `Performed` vs `Event`.** `Requested` = navigation the coordinator answers (go back, open detail, present a wireframe-built sheet, start a child flow), fires many times. `Performed` = a result the coordinator reacts to (logged in, onboarding completed), once per unit of work, the same word `BaseCoordinator` uses for `finish()`. `Event` = a modal effect over this screen that the ViewModel decides on, which the VC presents (alert, snackbar, toast); a control that only shows one presents it from its handler. Declare only the ones the module has.

### Coordinator

```swift
// A flow coordinator: its parent starts it with addChildAndStart; it pushes onto the parent's stack.
final class FooCoordinator: BaseCoordinator {
    override func start() { push(fooViewController) }

    // Computed var — fresh instance on each navigation, no stale state.
    // The coordinator never hands itself to a module: it supplies the closures and answers them.
    private var fooViewController: UIViewController {
        FooWireframe.createModule(
            onRequested: { [weak self] request in
                guard let self else { return }
                switch request {
                case .goBack: pop()                  // the entry screen leaves → this flow cancels itself
                case .detail: push(fooViewController)
                }
            },
            onPerformed: { [weak self] result in
                switch result {
                case .done: self?.finish()           // fires this coordinator's onPerformed exactly once
                }
            }
        )
    }
}

// The app's root coordinator owns the whole stack: start() calls set(_:), never push.
final class AppCoordinator: BaseCoordinator {
    override func start() { set(UIViewController()) }  // your home module

    func startFoo() {                                  // e.g. from the home module's onRequested
        addChildAndStart(FooCoordinator(
            navigationController: navigationController,
            onPerformed: { [weak self] _ in self?.pop() }   // the parent reacts to the result
        ))
    }
}
```

**The completion contract (get this right or flows silently break):**
- The child calls `finish()` when its flow *succeeds* → fires `onPerformed` exactly once, with the finished coordinator: a flow that produces a value exposes it as a property the parent reads there.
- `cancel()` fires **automatically** when the child's entry screen leaves the nav stack (back button, swipe-back, any pop) → deliberately does **not** fire `onPerformed`.
- The parent never invokes the closure itself, and the child never calls `finish()` for abandonment.

**A child flow in a sheet** (its own navigation controller) starts with `presentChild`, which gives it the endings a pushed child has: swiping the sheet down cancels it, and the sheet is dismissed whenever the flow ends. After `finish()`, `onPerformed` runs once the sheet is gone. Never dismiss the sheet in `onPerformed`, and don't adopt `UIAdaptivePresentationControllerDelegate` for this:

```swift
extension AppCoordinator {
    func presentFooSheet() {
        presentChild(FooCoordinator(
            navigationController: UINavigationController(),     // the sheet: the flow's own stack
            onPerformed: { [weak self] _ in self?.showNext() }  // runs once the sheet is gone
        ))
    }
}
```

The child's `start()` puts its first screen in that navigation controller (`set`) and styles the sheet before it's presented. A flow that finishes during `start()` is never presented.

### New API Domain (Router → Client → UseCase)

```swift
// Environment — define once per app (the Router below references it); it requires static `current` and `baseURLAsString`
enum AppEnvironment: Environment {
    case production
    static var current: AppEnvironment { .production }
    static var baseURLAsString: String { "https://api.example.com" }
    // baseURL: URL? comes free from the Environment default implementation
}

// Router
enum FooRouter { case list; case detail(String); case create(Encodable) }
struct CreateFooParams: Encodable { let value: String }   // encoded snake_case by default
extension FooRouter: Endpoint {
    var baseURL: URL?   { AppEnvironment.baseURL }
    var basePath: String { "/api" }
    var version: String  { "/v1" }
    var path: String {
        switch self {
        case .list:             "/foo"
        case .detail(let id):  "/foo/\(id)"
        case .create:           "/foo"
        }
    }
    var method: HTTPMethod {
        switch self { case .create: .post; default: .get }
    }
    var headers: HTTPHeaders {
        // Resolve the auth token inline from your app's storage. There is no Common-provided
        // token protocol — the token lives in an app-level Storage type (see Storage below).
        guard let token = AuthStorage().get()?.accessToken else { return .init() }
        return .init([.authorization(bearerToken: token)])
    }
    var parameters: Encodable? {
        switch self { case .create(let p): p; default: nil }
    }
}

// Client — DEFAULT for new code: AsyncBaseClient (structured concurrency). It doesn't deduplicate:
// abandon a request by cancelling the Task that awaits it.
final class FooClient: AsyncBaseClient {
    func list() async throws -> [Foo] { try await request(FooRouter.list) }
    func create(using params: CreateFooParams) async throws -> Foo { try await request(FooRouter.create(params)) }
}

// Callback style — use when integrating with callback-based coordinator flows
protocol FooClientProtocol: AnyObject {
    func list(result: @escaping NetworkResultHandler<[Foo]>)
    func create(using params: CreateFooParams, result: @escaping NetworkResultHandler<Foo>)
}
final class CallbackFooClient: BaseClient {}
extension CallbackFooClient: FooClientProtocol {
    func list(result: @escaping NetworkResultHandler<[Foo]>) {
        // #function keys the in-flight call: a new call cancels this client's earlier one, whose callback
        // then never fires. It is per instance: only a stored client deduplicates; one made per call sends every request.
        request(from: #function, FooRouter.list, result: result)
    }
    func create(using params: CreateFooParams, result: @escaping NetworkResultHandler<Foo>) {
        request(from: #function, FooRouter.create(params), result: result)
    }
}

// UseCase — match the client style: async use case over the async client
protocol FetchFooUseCase {
    func fetchFoo() async throws -> [Foo]
}
extension FetchFooUseCase {
    func fetchFoo() async throws -> [Foo] { try await FooClient().list() }
}
// Callback variant pairs with the callback client:
// extension FetchFooUseCase { func fetchFoo(onResult: @escaping NetworkResultHandler<[Foo]>) { CallbackFooClient().list(result: onResult) } }
// Conform the screen's ViewModel: extension FooViewModel: FetchFooUseCase {}
// (a coordinator conforms only for an app-level flow no screen owns, e.g. logout; a VC never does)
```

**Endpoint defaults:** `basePath` and `version` are empty, and `url` appends `basePath`, `version` and `path` to `baseURL` verbatim, so write the slashes yourself. Parameters become a JSON body for POST/PUT/PATCH (with `Content-Type: application/json` unless `headers` sets one) and the query string for GET/HEAD/DELETE, with snake_case keys; override the endpoint's `jsonEncoder` (a `JSONEncoder`) or `urlEncodedFormEncoder` (a `URLEncodedFormEncoder`) to change that: `var jsonEncoder: JSONEncoder { JSONEncoder() }` keeps keys as written. Both clients decode responses from snake_case (keys without underscores decode as they are); for another decoder call `HTTPService.request(_:decoder:)` directly.

### Storage

```swift
// Stored models conform to Storable (a typealias for Codable)
struct Foo: Storable { let value: String }

struct FooStorage {
    var type: KeyValueStore.StoreType { .secure }   // or .notSecure(.userDefaults)
    enum Keys: String { case foo }
}
extension FooStorage: SingleRawValueKeyValueObjectStorage {
    func add(item: Foo) { add(item: (.foo, item)) }
    func get() -> Foo?   { get(using: .foo) }
    func delete()         { remove(using: .foo) }
}

// The credentials the Router's headers read
struct Credentials: Storable { let accessToken: String }

struct AuthStorage {
    var type: KeyValueStore.StoreType { .secure }
    enum Keys: String { case credentials }
}
extension AuthStorage: SingleRawValueKeyValueObjectStorage {
    func add(item: Credentials) { add(item: (.credentials, item)) }
    func get() -> Credentials?   { get(using: .credentials) }
    func delete()                 { remove(using: .credentials) }
}
```

### Screen with Collection List

```swift
// The list screen's ViewModel MUST conform to CollectionViewable (item counts,
// cell view models, sizes) — the base VC reaches it at runtime; a VM without it
// compiles fine and renders an empty list.
// RevisionTrackable: the base VC reloads the list whenever `revision` moves; write no compare in the VC.
@MainActor
protocol FooListViewModelProtocol: CollectionViewable, RevisionTrackable, ViewModel, ViewLifecycleable {}

// BaseCollectionViewableViewController — NOT BaseViewModelableViewController — for screens with VList/HList
final class FooListViewController: BaseCollectionViewableViewController<FooListViewModelProtocol> {
    private lazy var list = VList(dataSource: self, delegate: self)   // dataSource is required — VList() does not compile
        .register(FooCell.self)
        // .register(FooHeaderView.self, kind: .header)               // supplementary views: see Section headers below
        .setConstraints { $0.snap(to: $1.safeAreaLayoutGuide) }

    @UIViewBuilder override var mainView: UIView { list }
    // An updateContent() override for other state calls super.updateContent() first: that's where the list reloads.
    // Work that depends on the rows (a count, a badge) goes in an override of listsDidReload(), which the base calls
    // once after it reloads: schedule it there (badge.setNeedsContentUpdate()), and don't read the rows, which load on
    // the list's next layout.
}

// FooListViewModel.swift — the cell contract the base VC calls at runtime.
// CollectionViewable = CollectionViewDataSourceable & CollectionViewDelegateable & CollectionViewSizeable.
@Observable @MainActor
final class FooListViewModel {
    private(set) var revision: Int = .zero                    // tracked: the base VC reloads the list when this moves
    @ObservationIgnored private var items: [FooCellViewModel] = [] { didSet { revision += 1 } }   // the array itself is NOT tracked
}
extension FooListViewModel: CollectionViewable {
    func getNumberOfSections() -> Int { 1 }                                                   // defaulted (1)
    func getNumberOfItems(in section: Int) -> Int { items.count }                             // REQUIRED
    func onReuseIdentifierRequested(in section: Int, at index: Int) -> String { FooCell.reuseIdentifier } // REQUIRED
    func onCellForItem(in section: Int, at index: Int) -> ViewModel? { items[index] }         // REQUIRED — bound via cell.viewModel
    func onSizeForItem(in section: Int, at index: Int, availableSize: Size) -> Size { (availableSize.width, 68) } // implement THIS one — (width, height) tuple
    // availableSize = list bounds minus adjusted content inset minus this section's inset, handed in by the base VC.
    // The legacy onSizeForItem(in:at:) still exists (defaults to zero; the availableSize hook forwards to it):
    // implement exactly one — neither, or a mistyped label, renders an empty list silently.
    func onItemSelected(in section: Int, at index: Int) { /* tap → intent / ViewEvent */ }    // defaulted no-op
    // Also defaulted: onInsetFor(section:), onMinimumLineSpacingFor(section:), onMinimumInteritemSpacingFor(section:),
    // and the header/footer trio below. Never hand-roll UICollectionViewDataSource in the VC.
}

// FooCell.swift — one cell view model per row, built by the list VM from its models.
protocol FooCellViewModelProtocol: ViewModel { var title: String { get } }
final class FooCellViewModel: FooCellViewModelProtocol {
    let title: String
    init(title: String) { self.title = title }
}

final class FooCell: BaseViewModelableCell<FooCellViewModelProtocol> {
    private lazy var titleLabel = UILabel().font(.appFont(style: .bold, size: 15)).textColor(.label)

    // ALL model-driven content goes here — never reference viewModel in mainView (it's nil at build time).
    // Runs after every viewModel assignment and, for @Observable models, after any tracked change.
    // viewModel is nil when the data source has no model for the item: clear the content, never return early,
    // or the recycled cell keeps showing the previous item.
    override func updateContent() {
        titleLabel.text(viewModel?.title)
    }

    // The root is pinned edge to edge to the content view unless it declares its own constraints;
    // declared ones are applied instead (as for BaseView), so a root that declares any pins all four edges.
    @UIViewBuilder override var mainView: UIView {
        VStack(spacing: 4) { titleLabel }.setConstraints { $0.snap(to: $1) }
    }
}
```

**Section headers / footers:** register with `.register(View.self, kind: .header/.footer)`; the ViewModel answers three hooks per kind — `on{Header,Footer}ItemReuseIdentifierRequested(in:) -> String`, `on{Header,Footer}ItemDataSourceRequested(in:) -> ViewModel?`, `onSizeFor{Header,Footer}Item(in:availableSize:) -> Size` (`(width:height:)` tuple; a vertical list uses only the height and stretches the view across its width, and `availableSize` has the section inset subtracted, so add it back when measuring against the full width). Size defaults to zero = not rendered; a non-zero size without a registered reuse identifier makes UIKit throw. Views subclass `BaseViewModelableReusableView<T>` and bind in `updateContent()` exactly like cells. Guide §5.

**Loading and empty states:** in `updateContent()`, mirror the loading flag with `setActivityIndicator(visible: viewModel.isLoading)` (it acts only on a change, so call it every pass), and show an empty or error state behind the cells with `list.backgroundView = viewModel.isEmpty ? emptyView : nil` (the chainable `.backgroundView(_:)` can't clear it).

**Above a visible tab bar:** override `bottomInsetForLastCollectionSection()` to return the bar's height; the base VC adds it to the last section's bottom inset.

---

## UI Building Rules

**Subview declarations:**
- `private lazy var` — always; never computed `var` for views that hold state

**Layout:**
- All UI via `VStack`/`HStack` — no manual `addSubview()` inside `mainView`
- `margins:` for internal padding, not wrapper views
- `setConstraints` handles `translatesAutoresizingMaskIntoConstraints` automatically
- Combine ALL constraints for a view in **one** `setConstraints {}` — calling twice overwrites
- Root content: `snap(to: $1.safeAreaLayoutGuide)`
- UIScrollView content: add `setWidth(to: $1.widthAnchor)` to prevent horizontal scroll
- Keyboard-aware forms (production standard): pin the bottom to the keyboard guide — `setConstraints { $0.snapLeadTopTrail(to: $1.safeAreaLayoutGuide); $0.pinBottom(to: $1.keyboardLayoutGuide.topAnchor) }`

**Stack alignment pitfall:**
- `alignment: .center` collapses `UIView`/`UIStackView` (no intrinsic width) → invisible
- Use `.fill` (default) + `textAlignment(.center)` on labels for visual centering
- `.center` is safe for `UILabel`, `UIImageView`, `UIButton` (they have intrinsic size)

**Stack distribution:**
- `.fill` — one view stretches to fill; use when content should expand
- `.equalSpacing` — each child keeps its size, even gaps between them
- `.fillEqually` — all children same size

**Component preferences (production standard):**
- Buttons: `UIButton(configuration: .filled()/.borderless()/.plain())` over `ActionButton`
- Cards: `VStack + .round() + .shadow()` over `CardView`
- Padded labels: `PaddingLabel(padding:)` — never wrap a `UILabel` in a container just for insets
- Pills/badges: `PaddingLabel(padding:)` with `setAsRoundedView()` and no radius, so the corners stay at half the height; add `numberOfLines()` for text that may wrap. `PillUILabel` is deprecated
- Gradients: `GradientView` — configure colors/locations/direction; never hand-roll CAGradientLayer
- Animated GIFs: `GIFImageView` (auto-pauses off-window; loops until `stopAnimating()` — loop-count metadata is ignored; `isPlayingGIF` is false while paused) — never add a GIF dependency
- Sign in with Apple: `AppleSignInButton().onTap { }` (`.adaptive` black/white by default; `init(type:style:)`) + `AppleLoginManager` kept in a property, `performLogin(from:)` once the VC is in a window (guide §18)
- Keyboard dismissal: `setupAsKeyboardDismissable()` — never hand-roll `view.onTap { endEditing }`
- `UILabel("text").numberOfLines()` — no argument defaults to 0 (unlimited)
- `imageView.loadImage(from: url)` — cache-first; auto-cancels only when `loadImage`
  is called again on the same view. In cells, call `cancelImageLoad()` in
  `prepareForReuse()` for reuse paths that don't immediately re-load.
- Options: `imageView.loadImage(from: url, options: .init(placeholder: UIImage(systemName: "photo"), transition: .fade(0.25)))`
- `ImageLoader` is an actor: `Task { await ImageLoader.shared.preload(urls: urls) }` for upcoming cells; `Task { await ImageLoader.shared.cancelPreloads() }` when the screen goes away

**No ZStack** — achieve layering via constraints (`.sendSelfToBack()`).

---

## Lifecycle Rules

```
init(viewModel:) → loadView() [mainView wrapped in a container view] → viewDidLoad → setupView()
→ viewWillAppear → viewIsAppearing → viewDidAppear
```

- `super.setupView()` always first
- `mainView`: purely declarative — no side effects, no network calls, no data reads
- Data binding in `setupView()`, not `mainView`
- Lifecycle work goes through hooks, not UIKit overrides, and both sides use the same names. Logic (loading data, starting a session that no view is bound to) goes in the ViewModel's `ViewLifecycleable` methods, listed below. A session bound to a view (the camera's `PreviewView`, a sign-in presented from the controller) belongs to the view controller, which owns the manager, reports outcomes to the ViewModel through intents and stops the session in its `onViewWillDisappear { }` closure (guide §18). View-only work (bar visibility) uses the closures every view controller has, `onViewWillAppear { vc in … }` and the rest, set in `setupView()` or by the coordinator on the instance it creates (`onViewDidLoad` has already fired by `setupView()`, so only the coordinator can set it).
- Observable state: read it in `updateContent()` (view/cell/VC), the only render point; the framework re-runs the hook on change (`ObservationMode.current`: native on 26, manual on 17–18). Never pair it with `didSet` or `setNeedsLayout`. A static screen's control may still write that screen's own views from its handler when no observed state drives them (guide §5).
- Self-sizing rows: `VList(dataSource: self, delegate: self) { $0.estimatedItemSize = UICollectionViewFlowLayout.automaticSize }` (the trailing closure configures the flow layout), and `onSizeForItem` returns `(availableSize.width, estimatedHeight)`: the list's own width, never `screenWidth`, because wider items are dropped and the list renders empty. A cell binds its content synchronously when its `viewModel` is assigned, so UIKit's measurement sees it.
- Observable view model checklist: `import Observation`; `@Observable @MainActor final class` + `@MainActor` protocol + `@MainActor static func createModule`; `@ObservationIgnored` on closures, `lazy var`s and arrays; collections behind a tracked `revision: Int`, with the view model protocol adopting `RevisionTrackable` so the base collection VC reloads its lists when it moves (no compare in the VC); an equal assignment doesn't notify, but every change does, so throttle values that change often (scroll and frame handlers) before writing them; `super.updateContent()` first; one-shot effects (snackbar, error) are a `ViewEvent<Event>?` slot taken by the VC's `ViewEventCursor` (one per slot) in the hook with `if let event = eventCursor.take(viewModel.event) { … }`, read before any early return (last-writer-wins between passes; a VC covered by a push or full-screen modal takes it on return, but one under a sheet takes it underneath, where its own `present(_:animated:)` fails: take it with `take(_:ifAble: presentedViewController.isNil)` and call `setNeedsContentUpdate()` once the sheet is dismissed, or use `presentAlertView` or `Snackbar`); bind a child view's view model once, not on every pass; a hook that reads a trait or sets a layer color through `cgColor` (`borderColor(_:)`) declares it, `override class var contentUpdateTraits: [UITrait] { [UITraitUserInterfaceStyle.self] }`, because iOS 17–18 re-run the hook only for declared traits (it costs a render on first display when the window's style differs, so declare only what the hook reads); a constraint whose constant the hook writes lives in a `lazy var` built from an anchor (`panel.heightAnchor.constraint(equalToConstant: 44)`), activated once in `setupView()`; animate it by writing the state through `animateContentChange { [weak self] in self?.viewModel.toggle() }`, one call on every OS (no `#available` or mode branch); never write observed state inside the hook (lost in manual mode: move it to `onViewWillAppear()` or a `Task`); `setActivityIndicator(visible: isLoading)` for spinners.
- `onUpdateProperties()` (ViewModel-side hook) is legacy: an escape hatch for code written before the contract — it needs a view to push into. New modules render in the VC's `updateContent()` only.
- `ViewLifecycleable` (ViewModel side, all defaulted): `onViewDidLoad`, `onViewWillAppear`, `onViewIsAppearing`, `onViewDidAppear`, `onViewWillLayoutSubviews`, `onViewDidLayoutSubviews`, `onViewWillDisappear`, `onViewDidDisappear`, `onUpdateProperties` (legacy). Load data in `onViewWillAppear()` / `onViewIsAppearing()`; the base VC calls them.
- Pull-to-refresh under the contract: `list.refreshControl = UIRefreshControl().onValueChanged { [weak self] in self?.viewModel.refresh() }`; the VM tracks `isRefreshing` and bumps `revision`; the VC mirrors `if !viewModel.isRefreshing, list.refreshControl?.isRefreshing == true { list.refreshControl?.endRefreshing() }` in `updateContent()`.

---

## Networking Result Handling

The ViewModel turns a request into observed state, and a failure into a `ViewEvent` the VC presents:

```swift
@Observable @MainActor
final class FooFeedViewModel {
    enum Event { case failed(message: String) }
    private(set) var revision = 0                        // the VC reloads the list when this changes
    private(set) var event: ViewEvent<Event>?
    @ObservationIgnored private(set) var foos: [Foo] = [] { didSet { revision += 1 } }

    func load() {
        Task { [weak self] in
            do {
                let foos = try await FooClient().list()
                self?.foos = foos
            } catch is CancellationError {
                return                                   // a cancelled Task is not a failure to report
            } catch {
                self?.event = .init(.failed(message: userMessage(for: error)))
            }
        }
    }
}

// App-side copy, defined once per app (a second copy is a redeclaration): NetworkError is not a LocalizedError,
// so its localizedDescription is a generic system string, and asString is diagnostic text for logs, not for users.
func userMessage(for error: Error) -> String {
    switch error as? NetworkError {
    case .requestError: "Check your connection and try again."
    case .responseError(let statusCode, _, _) where statusCode == 401: "Your session has expired."
    default: "Something went wrong. Please try again."
    }
}
```

The callback client's `NetworkResultHandler` wraps `Swift.Result` (frozen, so no `@unknown default`): `.success` becomes state and `.failure` becomes the event, as above.

## Interim Conventions (until the framework adds API)

Use these instead of inventing a variant per screen:

```swift
// 1. Product copy on alert buttons: pass the titles to the standard alert,
//    presentAlertView(type: .customAlert(title:message:), acceptTitle: "Save", cancelTitle: "Keep editing", …).
//    For richer content (an attributed message), a custom alert through its payload, as below.
//    The custom alert doesn't dismiss itself: every handler dismisses it.
extension FooViewController {
    func presentSaveConfirmation() {
        presentAlertView(
            viewModel: AlertViewModelPayload(
                title: "Save changes?",
                attributedMessage: .init(string: "You can edit them again later."),
                actionButtonTitle: "Save",
                cancelButtonTitle: "Keep editing",
                onActionButtonPressedHandler: { [weak self] in self?.dismiss(animated: true) { self?.viewModel.save() } },
                onCancelButtonPressedHandler: { [weak self] in self?.dismiss(animated: true) }
            ),
            onDismissRequested: { [weak self] in self?.dismiss(animated: true) }  // background tap
        )
    }
}

// 2. A request that needs an answer carries a `reply` closure as its last associated value. The view model
//    captures itself weakly in it and never waits on it. The coordinator calls it from the opened module's output,
//    at most once, when the answer exists, and never for an abandoned flow:
//    `case .pickDate(let initial, let reply):` … `reply(picked)`. A request that needs no answer carries none.
@Observable @MainActor
final class BookingViewModel {
    enum Requested { case pickDate(initial: Date, reply: Handler<Date>) }
    private(set) var date = Date()
    @ObservationIgnored private let onRequested: Handler<Requested>

    init(onRequested: @escaping Handler<Requested>) { self.onRequested = onRequested }

    func chooseDate() { onRequested(.pickDate(initial: date, reply: { [weak self] in self?.date = $0 })) }
}

// 3. Storage runs on the main thread only (FileStorage has no synchronization). The typed storage above
//    always builds its store from `type`, so code you unit-test takes a KeyValueStore instead, and tests
//    pass KeyValueStore(keyValueStorage: InMemoryKeyValueStorage()).
@MainActor
final class SessionRepository {
    private let store: KeyValueStore
    init(store: KeyValueStore = KeyValueStore(type: .secure)) { self.store = store }
    var credentials: Credentials? { store.get(using: "credentials") }
    func save(_ credentials: Credentials) { store.add(item: ("credentials", credentials)) }
}
```

---

## Fonts — AppFontFamily

Families are declared by the app, registered once at startup (no `UIAppFonts` plist entry), then used through `.appFont`. Font files must be bundle resources named after their PostScript names: `Family-Style` (`Montserrat-Bold.ttf`); the `rawValue` is the family's PostScript base name in camelCase (`varelaRound` → `VarelaRound-Regular`).

```swift
extension AppFontFamily {
    static let montserrat = AppFontFamily(rawValue: "montserrat")
}

// SceneDelegate / AppDelegate, once:
UIFont.register(fonts: [.montserrat])                                   // "ttf", all FontStyle cases; missing faces skipped
UIFont.register(fonts: [.inter], styles: [.regular, .bold], type: "otf")
UIFont.setPrimaryFamily(.montserrat)

// Anywhere:
.font(.appFont(style: .bold, size: 14))       // primary family (style defaults to .regular)
.font(.appFont(.montserrat, size: 13))        // explicit family, positional
```

- Styles: `.thin .extraLight .light .regular .medium .semiBold .bold .extraBold .black .italic`
- Unresolvable faces fall back to the system font at the matching weight — `.appFont` never fails
- Apps with a pre-existing local `appFont(style:size:)` helper keep resolving to it (Common's is `@_disfavoredOverload`); migrate by deleting the helper and calling `setPrimaryFamily`

---

## Form Validation — FieldsValidator

`FieldsValidator<Field: Hashable>` (`@MainActor`, shipped in Common) — declare rules per field, feed values, react to recomputed state. Never hand-roll validation.

```swift
@Observable @MainActor
final class SignUpViewModel {
    enum Field: Hashable { case email, password, confirmPassword }   // not private: the VC names it
    private(set) var validation: FieldsValidator<Field>.State?        // nil until the first keystroke
    @ObservationIgnored private var values: [Field: String] = [:]     // the validator stores none

    @ObservationIgnored private lazy var validator = FieldsValidator<Field>(
        rules: [
            .email:           [.notEmpty, .email],
            .password:        [.notEmpty, .minLength(6)],
            .confirmPassword: [.notEmpty, .matches(.password)]     // cross-field
        ],
        message: { field, rule in
            switch (field, rule) {
            case (.confirmPassword, .matches): "Passwords must match"
            default:                           rule.defaultMessage // return "" to enforce a rule silently
            }
        },
        onChange: { [weak self] state in self?.validation = state }
    )

    func set(_ value: String?, on field: Field) {
        values[field] = value
        validator.set(value, on: field)
    }

    func submit() {
        validator.touchAll()                                          // every failing rule becomes displayable
        guard validator.state.isValid else { return }
        // submit values[.email] and values[.password]
    }
}

// The VC feeds each field through the ViewModel and renders the state in updateContent():
//   emailField.onEditingChanged { [weak self] in self?.viewModel.set($0.text, on: .email) }
//   submitButton.isEnabled(viewModel.validation?.isValid ?? false)
//   emailErrorLabel.text(viewModel.validation?.fields[.email]?.message ?? "")
```

- Rules: `.notEmpty`, `.minLength/.maxLength(n)`, `.containsLetter/Lowercase/Uppercase/Number`, `.contains(CharacterSet)`, `.email`, `.rut`, `.matches(Field)`, `.differs(from: Field)`
- Touched-state is built in — a field shows no errors until its first `set`; call `touchAll()` on a submit attempt
- `state.isValid` ignores touched-state → drive the submit button with it; `set(nil, on:)` is treated as `""`
- Where it lives: in the ViewModel, as above (`@ObservationIgnored private lazy var`); its `onChange` publishes the state into an observed property, and the VC renders errors and submit gating from it in `updateContent()`. `State` = `isValid: Bool` + `fields: [Field: FieldState]`; `FieldState` = `isValid`, `isTouched`, `errors`, `message: String?`. The validator stores no values, so the ViewModel keeps the ones it submits. `Field` is nested and non-private so the VC can name it
- `.matches`/`.differs` compare against `""` for unset fields — pair `.matches` with `.notEmpty`

---

## Critical Gotchas

1. **`@MainActor` ≠ `DispatchQueue.main` in Xcode 26**: `DispatchQueue.main.async` / `dispatchOnMain` are not drained during `await fulfillment(of:)` in async test contexts. Use `Task { @MainActor in result(value) }` for callback delivery — not `DispatchQueue.main.async`.

2. **`setConstraints` stores one handler per view**: Calling it twice overwrites the first. Always combine: `view.setConstraints { $0.set(height: 44); $0.setWidth(to: $1.widthAnchor) }`.

3. **`alignment: .center` collapses `UIView` spacers**: Plain `UIView` has no intrinsic width — center alignment makes it zero-width and invisible. Use `.fill` + `textAlignment(.center)`.

4. **`viewModel` is nil in `mainView`**: In cells, all model-driven content goes in `updateContent()` (or a `viewModel didSet` for plain value models) — the view builder runs before `viewModel` is set. Assignment binds synchronously; later observable changes come on the next pass. Work that must run once per assignment (an image load) goes behind a guard on the bound value; `updateContent()` may run more than once.

5. **`BaseCollectionViewableViewController` not `BaseViewModelableViewController`** for screens with `VList`/`HList`. The collection base provides all dataSource/delegate boilerplate at zero cost.

6. **Wireframe VC properties in coordinators must be computed `var`**, not stored — ensures a fresh instance on each navigation, no stale state carried across presentations.

7. **`round(corners:radius:)` does not set `clipsToBounds`** — subviews can overflow. Use `setAsRoundedView(radius:)` when overflow must be hidden (avatars, images, badges).

8. **`NavigationBarSetupable` has no default implementation** — an empty conformance does not compile; the demo VCs don't adopt it. Adopt it on a VC only when that VC implements `setupNavigationBar()`.

9. **Logger**: a dictionary literal `Logger.log(["k": v])` prints in call-site order — never pass `caller:` explicitly (it falls back to the deprecated unordered overload). `Logger.forceEnable()` is Debug-source-only and absent from the SPM binary: consumers opt in with `Logger.isRuntimeForceEnabled(true)` **then** `<Type>.shouldLog(true)`, in that order.

10. **`updateContent()` is not `updateProperties()`**: never override UIKit's `updateProperties()` in a Common subclass — the base classes own it and forward to `updateContent()`. Trigger with `setNeedsContentUpdate()`.

---

## House Style (framework-side code)

When writing code that lives in `Common/` itself (full detail: guide §19):

- 3-line filename-only header; one primary symbol per file; `// MARK: - Symbol` per type; conformances as separate MARKed `extension Type: Protocol {}` blocks at file bottom.
- Capability protocols end `-able`; `*Requestable` = a capability to request something (`onXRequested`, default-implemented), not a module output (those are `onRequested` / `onPerformed` closures); behavior via protocol + constrained default implementation.
- Chainables: `@discardableResult func x(_:) -> Self { with { $0.x = ... } }`, one file per property.
- Closure and key/value types, in `Common/` and its DemoApp at any access level, go through Common's aliases (guide §19 has the full rule): `Action` = `() -> Void`; `CompletionHandler` = `(() -> Void)?`, for completions only (another optional closure stays `Action?`, and a stored `CompletionHandler` needs an explicit `= nil`); `Handler<T>` = `(T) -> Void`; `InOutHandler<T>` = `(T) -> T`; `ResultHandler<T>` = `(Result<T, Error>) -> Void`; `NetworkResultHandler<T>` = `(Result<T, NetworkError>) -> Void`; `CustomErrorResultHandler<T, E>` = `(Result<T, E>) -> Void`; `EmptyResultHandler` = `(EmptyResult<Error>) -> Void`; `NetworkEmptyResultHandler` = `(EmptyResult<NetworkError>) -> Void`; `CustomErrorEmptyResultHandler<E>` = `(EmptyResult<E>) -> Void`; `Tuple<K, V>` = `(key: K, value: V)`; `KeyValue<V>` = `(key: String, value: V)`; `UIView.ViewHandler` = `(UIView) -> Void`; `UIView.ViewAndSuperviewHandler` = `((view: UIView, superview: UIView)) -> Void`. A type no alias spells stays raw: `@MainActor` or `@Sendable` closures, `async` or `throws` ones, `inout` or two or more parameters, another result, a closure expression's own signature; the Alamofire-port encoders wait for the network-layer decision.
- `guard` or `if`, in `Common/` and its DemoApp: a `guard` states a precondition (its `else` only exits, and the main path follows at the outer level); an early return of a found result (a cache hit, a dispatch), a two-way branch, a side effect followed by more code and a result-builder body stay `if`; several outcomes of one value are a `switch`; a `[weak self]` closure that reaches `self` more than once opens with `guard let self else { return }`. Exception: in `updateContent()`, read every event slot before any early return and render a `nil` model as a state, because an early exit also stops tracking (guide §19 and §5).
- `.empty`/`.zero` over literals; in conditions, in `Common/` and its DemoApp, `.isNil` over `== nil`, `.isNotNil` over `!= nil` and `.isNotEmpty` over `!x.isEmpty` (a check that ends an optional chain takes the chain in parentheses, `(viewIfLoaded?.window).isNotNil`; the exceptions are those three properties' own declarations and the Alamofire-port encoders); DocC on every public symbol; `final` leaves, `open` bases, `@MainActor` UI types; defaults on nearly every parameter.

---

## New Screen Checklist (Appendix B)

- [ ] `final class MyVC: BaseViewModelableViewController<MyVMProtocol>` (or `BaseCollectionViewableViewController` if list)
- [ ] No initializer in a `BaseViewModelableViewController` subclass — `init(viewModel:)` is inherited; declaring `init?(coder:)` removes it (custom-`init` + unavailable `init?(coder:)` is for `BaseViewController` subclasses that take closures)
- [ ] ViewModel and `createModule` are `@MainActor`
- [ ] `@UIViewBuilder override var mainView: UIView` — declarative, no side effects
- [ ] `override func setupView()` calls `super.setupView()` first
- [ ] All subviews declared as `private lazy var`
- [ ] All closures use `[weak self]` + `guard let self else { return }`
- [ ] Lifecycle logic in the ViewModel's `ViewLifecycleable` methods (`onViewIsAppearing()`, `onViewWillDisappear()`) — not VC overrides
- [ ] ViewModel is `@Observable`; the VC renders its state in `updateContent()` (`super` first); one-shot effects are a `ViewEvent` slot taken through the VC's `ViewEventCursor` (one per slot, `take(_:ifAble:)`)
- [ ] ViewModel holds no `view`, `delegate` or coordinator reference; outputs are `onRequested` / `onPerformed` closures over nested `Requested` / `Performed` enums — declare only the ones the module has
- [ ] Lists size through `onSizeForItem(in:at:availableSize:)` — no `screenWidth` reads
- [ ] Networking via UseCase conformance on the ViewModel (never a VC; a coordinator only for app-level flows)
- [ ] Navigation fired through a VM intent → `onRequested(.x)`; modal effects over the screen (alert, snackbar) are `ViewEvent`s the VC presents
- [ ] Forms validate with `FieldsValidator` — never hand-rolled per-field checks

## New API Domain Checklist (Appendix C)

- [ ] `enum MyRouter` — one case per endpoint
- [ ] `extension MyRouter: Endpoint` — `baseURL`, `path`, `method`, `headers`, `parameters`; `basePath` / `version` are optional (see **Endpoint defaults**)
- [ ] Auth: resolve the token inline in `headers` from an app-level Storage type (no Common token protocol exists)
- [ ] Client, async (default for new code): `final class MyClient: AsyncBaseClient` with `async throws` methods calling `try await request(router)` (no dedup: cancel the awaiting `Task`)
- [ ] Or the callback style: `protocol MyClientProtocol: AnyObject`, `final class MyClient: BaseClient {}`, and `extension MyClient: MyClientProtocol` with `request(from: #function, ...)` calls (store the client to deduplicate)
- [ ] `protocol MyUseCase` + `extension MyUseCase` with default implementation, in the client's style
- [ ] Conform the screen's ViewModel to `MyUseCase`
