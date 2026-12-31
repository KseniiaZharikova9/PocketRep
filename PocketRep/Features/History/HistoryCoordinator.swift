import Observation

/// Knows which screen of the History tab is open.
@MainActor
@Observable
final class HistoryCoordinator {
    /// The navigation stack also changes it when the user goes back.
    var path: [HistoryRoute] = []

    func open(_ route: HistoryRoute) { path.open(route) }
}
