import SwiftUI

/// Every screen the Today and Plan tabs can open. Their coordinators keep the open ones in one path.
/// A link that holds its screen directly must not be mixed in: the stack then puts the next screen under it.
enum PlanRoute: Hashable {
    case allWeeks
    case sources
    case privacy
    /// One workout of one week. The week is part of it, because every week has the same days.
    case workout(WorkoutPosition)
}

extension View {
    func planDestinations(
        store: TrainingStore, workoutBuilder: NextWorkoutBuilder, workoutCoordinator: WorkoutCoordinator,
        onOpen: @escaping (PlanRoute) -> Void
    ) -> some View {
        navigationDestination(for: PlanRoute.self) { route in
            switch route {
            case .allWeeks: AllWeeksView(store: store, workoutBuilder: workoutBuilder, onOpen: onOpen).logsScreen(.allWeeks)
            case .sources: SourcesView().logsScreen(.sources)
            case .privacy: PrivacyView()
            case .workout(let position):
                TrainingDayDestinationView(
                    position: position, store: store, workoutBuilder: workoutBuilder, workoutCoordinator: workoutCoordinator
                )
                .logsScreen(.trainingDay)
            }
        }
    }
}
