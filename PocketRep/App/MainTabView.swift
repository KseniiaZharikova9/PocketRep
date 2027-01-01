import SwiftUI

/// Everything after onboarding. Owns the store that all tabs share.
struct MainTabView: View {
    @State private var store: TrainingStore
    @State private var workoutCoordinator: WorkoutCoordinator
    @State private var todayCoordinator = TodayCoordinator()
    @State private var planCoordinator = PlanCoordinator()
    @State private var historyCoordinator = HistoryCoordinator()
    /// Asked once, when the first workout is over and its screen is closed.
    @State private var asksAboutDiagnostics = false
    private let dependencies: AppDependencies
    private let onStartOver: () async -> Void
    private let onBringBack: () async -> Void
    @Environment(\.scenePhase) private var scenePhase

    init(
        session: TrainingSession, dependencies: AppDependencies, onStartOver: @escaping () async -> Void,
        onBringBack: @escaping () async -> Void
    ) {
        _store = State(initialValue: session.store)
        _workoutCoordinator = State(initialValue: session.workoutCoordinator)
        self.dependencies = dependencies
        self.onStartOver = onStartOver
        self.onBringBack = onBringBack
    }

    var body: some View {
        TabView {
            Tab(.tabToday, systemImage: Icon.today) {
                TodayView(
                    coordinator: todayCoordinator, store: store, workoutCoordinator: workoutCoordinator,
                    workoutBuilder: dependencies.workoutBuilder, language: dependencies.language, editor: dependencies.editor,
                    advisor: dependencies.advisor, onStartOver: onStartOver
                )
                .logsScreen(.today)
            }
            Tab(.tabPlan, systemImage: Icon.plan) {
                PlanView(
                    coordinator: planCoordinator, store: store, workoutCoordinator: workoutCoordinator,
                    workoutBuilder: dependencies.workoutBuilder, editor: dependencies.editor,
                    onBringBack: onBringBack
                )
                .logsScreen(.plan)
            }
            Tab(.tabHistory, systemImage: Icon.history) {
                HistoryView(coordinator: historyCoordinator, store: store, catalog: dependencies.catalog, now: workoutCoordinator.now)
                    .logsScreen(.history)
            }
        }
        .task {
            await store.load()
            await store.setWeightUnit(dependencies.language.weightUnit)
            workoutCoordinator.removeLeftoverActivity()
            askAboutDiagnostics()
        }
        // The days since the last workout count too.
        .onChange(of: scenePhase) { if scenePhase == .active, store.isLoaded { store.refreshPredictions() } }
        .onChange(of: dependencies.language.current) { workoutCoordinator.languageChanged() }
        .onChange(of: dependencies.language.weightUnit) {
            workoutCoordinator.languageChanged()
            Task { await store.setWeightUnit(dependencies.language.weightUnit) }
        }
        // The country can become known after the workouts are loaded.
        .onChange(of: dependencies.diagnostics.isAvailable) { askAboutDiagnostics() }
        .sheet(isPresented: $asksAboutDiagnostics, onDismiss: declineWithoutAnswer) {
            DiagnosticsQuestionView {
                dependencies.diagnostics.answer($0)
                asksAboutDiagnostics = false
            }
        }
        .fullScreenCover(item: $workoutCoordinator.active, onDismiss: askAboutDiagnostics) {
            WorkoutView(model: $0, coordinator: workoutCoordinator).logsScreen(.workout).storeErrorAlert(store)
        }
        .storeErrorAlert(store, isActive: workoutCoordinator.active == nil)
    }

    /// The user knows the app by then, and can tell what the question is about.
    private func askAboutDiagnostics() {
        asksAboutDiagnostics =
            dependencies.diagnostics.needsAnswer && !store.workouts.isEmpty && workoutCoordinator.active == nil && store.error == nil
    }

    /// Closing the question without an answer is a no.
    private func declineWithoutAnswer() { if dependencies.diagnostics.needsAnswer { dependencies.diagnostics.answer(false) } }
}

private extension View {
    /// The alert has to come from the screen in front.
    func storeErrorAlert(_ store: TrainingStore, isActive: Bool = true) -> some View {
        alert(
            Text(.alertTitle),
            isPresented: Binding {
                isActive && store.error != nil
            } set: {
                if !$0 { store.error = nil }
            },
            presenting: store.error
        ) { _ in
            Button(.alertDismiss, role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
    }
}
