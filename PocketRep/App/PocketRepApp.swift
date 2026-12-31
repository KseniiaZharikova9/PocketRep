import SwiftUI

@main
struct PocketRepApp: App {
    private let dependencies: AppDependencies
    @State private var coordinator: AppCoordinator

    init() {
        #if DEBUG
            let dependencies = SampleTraining(environment: ProcessInfo.processInfo.environment)?.dependencies() ?? .live()
        #else
            let dependencies = AppDependencies.live()
        #endif
        self.dependencies = dependencies
        _coordinator = State(initialValue: dependencies.makeAppCoordinator())
    }

    var body: some Scene {
        WindowGroup { RootView(coordinator: coordinator, dependencies: dependencies) }
    }
}
