import SwiftUI

struct RootView: View {
    @Bindable var coordinator: AppCoordinator
    let dependencies: AppDependencies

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
                    model: dependencies.makeOnboarding { await coordinator.accept($0) })
            case .ready(let plan):
                if let repository = coordinator.repository {
                    MainTabView(
                        store: dependencies.makeStore(plan, repository: repository), dependencies: dependencies,
                        onStartOver: { await coordinator.startOver() }, onBringBack: { await coordinator.bringBack() }
                    )
                    // Another plan gets screens of its own.
                    .id(plan)
                }
            }
        }
        .task { await coordinator.start() }
        .task { await dependencies.movementModel.load() }
        .alert(Text(.alertTitle), isPresented: hasError, presenting: coordinator.error) { _ in
            Button(.alertDismiss, role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
        .environment(\.locale, dependencies.language.locale)
        .environment(dependencies.language)
        .environment(\.ruleBook, dependencies.ruleBook)
        .environment(\.setSources, dependencies.workoutBuilder.scheme.sources)
        .environment(\.weightSources, WeightSources(dependencies.startingWeights, catalog: dependencies.catalog))
        .environment(\.exerciseCatalog, dependencies.catalog)
    }

    private var hasError: Binding<Bool> {
        Binding {
            coordinator.error != nil
        } set: {
            if !$0 { coordinator.error = nil }
        }
    }
}
