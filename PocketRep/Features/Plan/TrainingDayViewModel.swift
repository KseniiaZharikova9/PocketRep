import Foundation

struct TrainingDayViewModel {
    struct Row: Identifiable {
        let planned: PlannedExercise
        let exercise: Exercise
        /// Nil for a later week, where the results before it decide the weight, and for a deleted workout.
        let weightSuggestion: WeightSuggestion?
        /// The warm-up first. Without weights where there is no suggestion.
        let sets: [PlannedSet]
        var id: String { planned.id }
    }

    let day: TrainingDay
    let week: Int
    /// The week has not begun, so it can be read but not started.
    let isLater: Bool
    /// The user deleted its results, and the plan went on.
    let isDeleted: Bool
    var canStart: Bool { !isLater && !isDeleted }
    let leavesOutBar: Bool
    let rows: [Row]

    /// A protected area left only a gentler exercise for some muscle.
    let isProtective: Bool
    let protectedAreas: Set<Limitation>
    /// Why the workout differs from the plan.
    let reasons: [LoadReduction.Reason]
    let loadReduction: LoadReduction?
    /// Small exercises the plan has no time for on this day.
    let leftOutForTime: [Exercise]

    init(day: TrainingDay, week: Int? = nil, plan: TrainingPlan, history: [WorkoutLog], workoutBuilder: NextWorkoutBuilder, now: Date) {
        let current = BlockProgress(plan: plan, workouts: history).currentWeek ?? PlanConstants.weeksInTrainingBlock
        let week = week ?? current
        let isLater = week > current
        self.week = week
        self.isLater = isLater
        let isDeleted = plan.deletedWorkouts.contains(WorkoutPosition(block: plan.block, week: week, day: day.id))
        self.isDeleted = isDeleted
        // What the user said about today does not reach another week.
        let isOnlyPlan = isLater || isDeleted
        let loadReduction =
            isOnlyPlan
            ? workoutBuilder.blocks.loadReduction(week: week, plan: plan)
            : workoutBuilder.loadReduction(plan: plan, history: history, now: now)
        let workout = workoutBuilder.workout(day, plan: plan, loadReduction: loadReduction)
        let weightSuggestions = workoutBuilder.weightSuggestions(
            for: workout, plan: plan, history: history, loadReduction: loadReduction, week: week, now: now)
        self.loadReduction = loadReduction
        protectedAreas = plan.profile.limitations
        reasons = workoutBuilder.reasons(for: day, plan: plan, loadReduction: loadReduction)
        isProtective =
            !plan.profile.limitations.isEmpty && workout.exercises.contains { workoutBuilder.catalog[$0.exerciseID]?.role == .secondary }
        self.day = workout
        // A workout made shorter today has its own reason.
        let isShortened = loadReduction?.parts.contains { $0.maxMinutes != nil } ?? false
        leftOutForTime = isShortened ? [] : (workout.leftOutForTime ?? []).compactMap { workoutBuilder.catalog[$0.exerciseID] }
        leavesOutBar = workoutBuilder.leavesOutBar(on: workout, plan: plan)
        rows = workout.exercises.compactMap { item in
            guard let exercise = workoutBuilder.catalog[item.exerciseID], let weightSuggestion = weightSuggestions[item.exerciseID] else {
                return nil
            }
            guard isOnlyPlan else {
                return Row(planned: item, exercise: exercise, weightSuggestion: weightSuggestion, sets: weightSuggestion.sets)
            }
            return Row(
                planned: item, exercise: exercise, weightSuggestion: nil,
                sets: weightSuggestion.sets.map { PlannedSet(kind: $0.kind, role: $0.role, count: $0.count) })
        }
    }
}
