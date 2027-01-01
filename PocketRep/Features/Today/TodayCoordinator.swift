import Observation

/// Knows which screen of the Today tab is open.
@MainActor
@Observable
final class TodayCoordinator {
    enum Sheet: Identifiable, Equatable {
        case adjustment, planSettings, settings, logForgottenWorkout, emptyBarQuestions
        case newBlock(NewBlockOffer)

        var id: String {
            switch self {
            case .adjustment: "adjustment"
            case .planSettings: "planSettings"
            case .settings: "settings"
            case .logForgottenWorkout: "logForgottenWorkout"
            case .emptyBarQuestions: "emptyBarQuestions"
            case .newBlock: "newBlock"
            }
        }
    }

    /// The navigation stack also changes it when the user goes back.
    var path: [PlanRoute] = []
    var sheet: Sheet?

    func open(_ route: PlanRoute) { path.open(route) }
    func present(_ sheet: Sheet) { self.sheet = sheet }
}
