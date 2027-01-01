import SwiftUI

/// Everything after onboarding. Owns the store that all tabs share.
struct MainTabView: View {
    @State private var store: TrainingStore
    @State private var workoutCoordinator: WorkoutCoordinator
    @State private var todayCoordinator = TodayCoordinator()
    @State private var planCoordinator = PlanCoordinator()
    @State private var historyCoordinator = HistoryCoordinator()
    private let dependencies: AppDependencies
    private let onStartOver: () async -> Void
    private let onBringBack: () async -> Void
    @Environment(\.scenePhase) private var scenePhase

    init(
        store: TrainingStore, dependencies: AppDependencies, onStartOver: @escaping () async -> Void,
        onBringBack: @escaping () async -> Void
    ) {
        _store = State(initialValue: store)
        _workoutCoordinator = State(
            initialValue: WorkoutCoordinator(store: store, workoutBuilder: dependencies.workoutBuilder, alerts: dependencies.restAlerts))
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
                    advisor: dependencies.advisor
                )
                .logsScreen(.today)
            }
            Tab(.tabPlan, systemImage: Icon.plan) {
                PlanView(
                    coordinator: planCoordinator, store: store, workoutCoordinator: workoutCoordinator,
                    workoutBuilder: dependencies.workoutBuilder, editor: dependencies.editor,
                    onStartOver: onStartOver, onBringBack: onBringBack
                )
                .logsScreen(.plan)
            }
            Tab(.tabHistory, systemImage: Icon.history) {
                HistoryView(coordinator: historyCoordinator, store: store, catalog: dependencies.catalog, now: workoutCoordinator.now)
                    .logsScreen(.history)
            }
        }
        .task { await store.load() }
        // The days since the last workout count too.
        .onChange(of: scenePhase) { if scenePhase == .active, store.isLoaded { store.refreshPredictions() } }
        .onChange(of: dependencies.language.current) { workoutCoordinator.languageChanged() }
        .fullScreenCover(item: $workoutCoordinator.active) {
            WorkoutView(model: $0, coordinator: workoutCoordinator).logsScreen(.workout).storeErrorAlert(store)
        }
        .storeErrorAlert(store, isActive: workoutCoordinator.active == nil)
    }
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
