import AppIntents
import SwiftUI

@main
struct PocketRepApp: App {
    private let dependencies: AppDependencies
    private let sessions: TrainingSessionKeeper
    @State private var coordinator: AppCoordinator

    init() {
        #if DEBUG
            let dependencies = SampleTraining(environment: ProcessInfo.processInfo.environment)?.dependencies() ?? .live()
        #else
            let dependencies = AppDependencies.live()
        #endif
        self.dependencies = dependencies
        let coordinator = dependencies.makeAppCoordinator(), sessions = dependencies.makeSessionKeeper()
        self.sessions = sessions
        _coordinator = State(initialValue: coordinator)
        let remote = WorkoutRemote(coordinator: coordinator, sessions: sessions)
        AppDependencyManager.shared.add(
            dependency: WorkoutCommandReceiver { command, stepID in await remote.perform(command, stepID: stepID) })
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
                if let comparison = BarbellComparison(environment: ProcessInfo.processInfo.environment) { comparison } else { root }
            #else
                root
            #endif
        }
    }

    private var root: some View { RootView(coordinator: coordinator, dependencies: dependencies, sessions: sessions) }
}
