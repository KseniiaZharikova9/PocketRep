/// Carries a button on the Lock Screen to the workout, also when the system started the app only for that.
@MainActor
struct WorkoutRemote {
    let coordinator: AppCoordinator
    let sessions: TrainingSessionKeeper

    func perform(_ command: WorkoutCommand, stepID: String) async {
        await coordinator.start()
        guard case .ready(let plan) = coordinator.phase, let repository = coordinator.repository else { return }
        let session = sessions.session(for: plan, repository: repository)
        await session.store.load()
        await session.workoutCoordinator.perform(command, stepID: stepID)
    }
}
