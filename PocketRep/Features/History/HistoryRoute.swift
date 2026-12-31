/// Every screen the History tab can open.
enum HistoryRoute: Hashable {
    case workout(WorkoutLog.ID)
    case exercise(Exercise.ID)
}
