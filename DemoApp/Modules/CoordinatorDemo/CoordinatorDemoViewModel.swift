//
//  CoordinatorDemoViewModel.swift
//  DemoApp
//

import Common
import Foundation
import Observation

// MARK: - CoordinatorEvent

struct CoordinatorEvent {
    let icon: String
    let message: String
    let delta: Int
    let time: Date = .init()
}

// MARK: - CoordinatorDemoViewModelProtocol

@MainActor
protocol CoordinatorDemoViewModelProtocol: ViewModel {
    var children: Int { get }
    var navStack: Int { get }
    var eventCount: Int { get }
    /// Moves whenever `events` changes. The log itself isn't observed: the controller compares this first.
    var revision: Int { get }
    /// Newest first.
    var events: [CoordinatorEvent] { get }
    func launchChild()
    func launchDeepFlow()
    func presentSheet()
    func presentSheetFlow()
    func requestStatsRefresh()
}

// MARK: - CoordinatorDemoViewModel

/// The coordinator writes stats and events into this observable model (an input, like any
/// other data source); the controller renders them in `updateContent()`. Requests go out
/// through `onRequested`; nothing here points back at the controller or the coordinator.
@Observable
@MainActor
final class CoordinatorDemoViewModel: CoordinatorDemoViewModelProtocol {
    /// Flows and modals the coordinator starts, plus a stats refresh only it can answer.
    enum Requested { case launchChild, launchDeepFlow, presentSheet, presentSheetFlow, refreshStats }

    private(set) var children: Int = .zero
    private(set) var navStack: Int = .zero
    private(set) var eventCount: Int = .zero
    private(set) var revision: Int = .zero
    @ObservationIgnored private(set) var events: [CoordinatorEvent] = [] { didSet { revision += 1 } }

    @ObservationIgnored private let onRequested: Handler<Requested>

    init(onRequested: @escaping Handler<Requested>) {
        self.onRequested = onRequested
    }

    func launchChild() { onRequested(.launchChild) }
    func launchDeepFlow() { onRequested(.launchDeepFlow) }
    func presentSheet() { onRequested(.presentSheet) }
    func presentSheetFlow() { onRequested(.presentSheetFlow) }
    func requestStatsRefresh() { onRequested(.refreshStats) }

    func logAndRefresh(_ event: CoordinatorEvent, children: Int, navStack: Int) {
        events.insert(event, at: .zero)
        eventCount += 1
        refreshStats(children: children, navStack: navStack)
    }

    func refreshStats(children: Int, navStack: Int) {
        // No guard needed: assigning an equal value doesn't notify (the @Observable macro compares first).
        self.children = children
        self.navStack = navStack
    }
}
