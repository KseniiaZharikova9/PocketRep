/// What the screens and the buttons on the Lock Screen share while one plan is open.
@MainActor
final class TrainingSession {
    let store: TrainingStore
    let workoutCoordinator: WorkoutCoordinator

    init(store: TrainingStore, workoutCoordinator: WorkoutCoordinator) {
        self.store = store
        self.workoutCoordinator = workoutCoordinator
    }
}

/// Keeps the one open session, so a button on the Lock Screen never works on a second copy of the workout.
@MainActor
final class TrainingSessionKeeper {
    typealias Factory = (TrainingPlan, any TrainingRepository) -> TrainingSession

    private let makeSession: Factory
    private var open: (plan: TrainingPlan, session: TrainingSession)?

    init(makeSession: @escaping Factory) { self.makeSession = makeSession }

    /// - Parameter plan: as it was when the app opened it. Later changes are in the store.
    func session(for plan: TrainingPlan, repository: any TrainingRepository) -> TrainingSession {
        if let open, open.plan == plan { return open.session }
        let session = makeSession(plan, repository)
        open = (plan, session)
        return session
    }

    /// The plan was set aside. The same one can be opened again later, with other workouts.
    func close() {
        open?.session.workoutCoordinator.forgetWorkout()
        open = nil
    }
}
