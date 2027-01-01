/// Problems with workouts that the user is told about in an alert.
enum TrainingStoreError: Error, Equatable, CaseIterable { case unreadable, notSaved, notDeleted }

extension TrainingStoreError {
    /// The same problem in the log.
    var problem: AppProblem {
        switch self {
        case .unreadable: .workoutsUnreadable
        case .notSaved: .workoutNotSaved
        case .notDeleted: .workoutNotDeleted
        }
    }
}
