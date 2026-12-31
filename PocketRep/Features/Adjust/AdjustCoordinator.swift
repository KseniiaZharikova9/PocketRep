import Observation

/// Knows which question or answer of the sheet is open.
@MainActor
@Observable
final class AdjustCoordinator {
    /// The navigation stack also changes it when the user goes back.
    var path: [AdjustRoute] = []

    func open(_ route: AdjustRoute) { path.open(route) }
}
