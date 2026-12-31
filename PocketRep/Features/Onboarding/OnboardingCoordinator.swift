import Observation

/// Leads through the questions, one screen after the other.
@MainActor
@Observable
final class OnboardingCoordinator {
    /// The open questions. The navigation stack also changes it when the user goes back.
    var path: [OnboardingStep] = []

    func start() {
        guard path.isEmpty else { return }
        path = OnboardingStep.allCases.first.map { [$0] } ?? []
    }

    /// Opens the next question.
    /// - Parameter onLastStep: called instead when there is none.
    func finish(_ step: OnboardingStep, onLastStep: () async -> Void) async {
        guard path.last == step else { return }
        if let next = step.next { path.append(next) } else { await onLastStep() }
    }
}
