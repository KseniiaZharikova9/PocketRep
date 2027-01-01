import SwiftUI

struct OnboardingView: View {
    @State private var model: OnboardingViewModel
    @State private var coordinator: OnboardingCoordinator

    private let language: LanguageService
    /// Nil when there is no earlier plan to bring back.
    private let onBringBack: (() async -> Void)?

    init(
        language: LanguageService, onBringBack: (() async -> Void)? = nil, model: @autoclosure @escaping () -> OnboardingViewModel,
        coordinator: @autoclosure @escaping () -> OnboardingCoordinator = OnboardingCoordinator()
    ) {
        self.language = language
        self.onBringBack = onBringBack
        _model = State(initialValue: model())
        _coordinator = State(initialValue: coordinator())
    }

    var body: some View {
        Group {
            if let plan = model.plan {
                PlanReadyView(plan: plan, isSaving: model.isOpening, onBack: model.changeAnswers) { Task { await model.openPlan() } }
            } else {
                questions
            }
        }
        .sensoryFeedback(.success, trigger: model.plan != nil) { _, isReady in isReady }
        .sensoryFeedback(trigger: model.error) { _, error in error == nil ? nil : .error }
    }

    private var questions: some View {
        NavigationStack(path: $coordinator.path) {
            WelcomeView(onBringBack: onBringBack) { coordinator.start() }
                .toolbar { LanguageMenu(settings: language) }
                .navigationDestination(for: OnboardingStep.self) { step in
                    OnboardingStepView(step: step, model: model, language: language) {
                        model.finished(step)
                        await coordinator.finish(step, onLastStep: model.createPlan)
                    }
                }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: coordinator.path.count) { $1 > $0 }
    }
}
