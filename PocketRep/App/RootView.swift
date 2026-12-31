import SwiftUI

struct RootView: View {
    @Bindable var coordinator: AppCoordinator
    let dependencies: AppDependencies
    let sessions: TrainingSessionKeeper

    var body: some View {
        Group {
            switch coordinator.phase {
            case .loading:
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackdrop()
            case .storageUnavailable:
                StorageUnavailableView { await coordinator.retry() }
            case .onboarding:
                OnboardingView(
                    language: dependencies.language, onBringBack: coordinator.canBringBack ? { await coordinator.bringBack() } : nil,
                    model: dependencies.makeOnboarding { await coordinator.accept($0) }
                )
                .logsScreen(.onboarding)
            case .ready(let plan):
                if let repository = coordinator.repository {
                    MainTabView(
                        session: sessions.session(for: plan, repository: repository), dependencies: dependencies,
                        onStartOver: { await coordinator.startOver() }, onBringBack: { await coordinator.bringBack() }
                    )
                    // Another plan gets screens of its own.
                    .id(plan)
                }
            }
        }
        .task { await coordinator.start() }
        .onChange(of: coordinator.phase) { if coordinator.phase == .onboarding { sessions.close() } }
        .task { await dependencies.movementModel.load() }
        .alert(Text(.alertTitle), isPresented: hasError, presenting: coordinator.error) { _ in
            Button(.alertDismiss, role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
        .sheet(isPresented: asksAboutDiagnostics) { DiagnosticsQuestionView(onAnswer: dependencies.diagnostics.answer) }
        .environment(\.locale, dependencies.language.locale)
        .environment(\.appLogger, dependencies.logger)
        .environment(dependencies.diagnostics)
        .environment(dependencies.language)
        .environment(\.ruleBook, dependencies.ruleBook)
        .environment(\.setSources, dependencies.workoutBuilder.scheme.sources)
        .environment(\.weightSources, WeightSources(dependencies.startingWeights, catalog: dependencies.catalog))
        .environment(\.exerciseCatalog, dependencies.catalog)
    }

    /// Not over the start and not over an alert. Closing the question without an answer is a no.
    private var asksAboutDiagnostics: Binding<Bool> {
        Binding {
            guard dependencies.diagnostics.needsAnswer, coordinator.error == nil else { return false }
            return coordinator.phase != .loading && coordinator.phase != .storageUnavailable
        } set: {
            if !$0, dependencies.diagnostics.needsAnswer { dependencies.diagnostics.answer(false) }
        }
    }

    private var hasError: Binding<Bool> {
        Binding {
            coordinator.error != nil
        } set: {
            if !$0 { coordinator.error = nil }
        }
    }
}
