/// A block is a few building weeks and one lighter week. Then the next block starts.
struct BlockRules: Sendable {
    func isLighter(week: Int) -> Bool { week == PlanConstants.lighterWeekOfBlock }

    /// Such a workout says nothing about progress.
    func isEasy(_ workout: WorkoutLog) -> Bool { workout.wasEasy ?? isLighter(week: workout.position.week) }

    /// Nil in a normal week, and when the user chose to train as usual.
    func loadReduction(week: Int, plan: TrainingPlan) -> LoadReduction? {
        isLighter(week: week) && plan.skippedLighterBlock != plan.block
            ? LoadReduction(reason: .lighterWeek, isEasierWorkout: true) : nil
    }
}
