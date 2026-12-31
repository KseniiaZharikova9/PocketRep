import Observation

/// Knows which screen of the Plan tab is open.
@MainActor
@Observable
final class PlanCoordinator {
    enum Sheet: Identifiable {
        case adjustment, planSettings
        var id: Self { self }
    }

    /// The navigation stack also changes it when the user goes back.
    var path: [PlanRoute] = []
    var sheet: Sheet?

    func open(_ route: PlanRoute) { path.open(route) }
    func present(_ sheet: Sheet) { self.sheet = sheet }
}
