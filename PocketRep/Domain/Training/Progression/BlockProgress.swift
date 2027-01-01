/// Where the user is in the block. Worked out from the finished workouts and the deleted older ones, so a break of any length changes nothing.
struct BlockProgress: Sendable {
    enum State: Sendable { case done, next, upcoming }

    struct PlannedWorkout: Identifiable, Sendable {
        let day: TrainingDay
        let state: State
        var id: TrainingDay.ID { day.id }
    }

    let block: Int
    private let days: [TrainingDay]
    private let done: Set<WorkoutPosition>

    init(plan: TrainingPlan, workouts: [WorkoutLog]) {
        block = plan.block
        days = plan.schedule.days
        done = Set(workouts.lazy.map(\.position)).union(plan.deletedWorkouts).filter { $0.block == plan.block }
    }

    /// Nil when the whole block is done.
    var currentWeek: Int? { (1...PlanConstants.weeksInTrainingBlock).first { !isDone(week: $0) } }

    var nextDay: TrainingDay? { currentWeek.flatMap { week in days.first { !isDone($0, week: week) } } }

    /// The week before was completed and nothing of this one is done yet.
    var startsNewWeek: Bool {
        guard let currentWeek, currentWeek > 1 else { return false }
        return !days.contains { isDone($0, week: currentWeek) }
    }

    func isDone(week: Int) -> Bool { days.allSatisfy { isDone($0, week: week) } }

    func workouts(week: Int) -> [PlannedWorkout] {
        let next = week == currentWeek ? nextDay?.id : nil
        return days.map { day in
            PlannedWorkout(day: day, state: isDone(day, week: week) ? .done : day.id == next ? .next : .upcoming)
        }
    }

    private func isDone(_ day: TrainingDay, week: Int) -> Bool {
        done.contains(WorkoutPosition(block: block, week: week, day: day.id))
    }
}
