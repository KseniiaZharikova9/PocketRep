import Foundation

/// Joins a saved exercise of the workout with the plan, the history and the next weight.
struct WorkoutEntryBuilder {
    let workoutBuilder: NextWorkoutBuilder
    let plan: TrainingPlan
    /// Finished workouts, newest first.
    let history: [WorkoutLog]
    let predictions: PersonalPredictions
    let loadReduction: LoadReduction?
    let startedAt: Date

    func entry(_ entry: WorkoutDraft.Entry, on day: TrainingDay) -> WorkoutEntry? {
        guard let planned = entry.planned ?? day.exercises.first(where: { $0.exerciseID == entry.exerciseID }),
            let exercise = workoutBuilder.catalog[entry.exerciseID]
        else { return nil }
        let machine = entry.machine ?? 1
        return WorkoutEntry(
            planned: planned, exercise: exercise, sets: entry.sets, last: lastLog(of: entry.exerciseID, machine: machine),
            weightSuggestion: weightSuggestion(for: planned, exercise, machine: machine), firstSetAnswer: entry.firstSetAnswer,
            machine: machine,
            steps: WeightSteps(
                exercise, step: plan.machine(for: exercise.id).step(of: machine),
                heaviest: plan.machine(for: exercise.id).heaviest(of: machine),
                bodyWeightKg: plan.profile.weightKg, unit: plan.profile.weightUnit))
    }

    func weightSuggestion(for planned: PlannedExercise, _ exercise: Exercise, machine: Int) -> WeightSuggestion {
        workoutBuilder.weightSuggestion(
            for: planned, exercise: exercise, machine: machine, plan: plan, history: history,
            loadReduction: loadReduction, now: startedAt)
    }

    /// - Parameter sets: how many are left, when some were done with another exercise.
    func draftEntry(for planned: PlannedExercise, _ exercise: Exercise, sets: Int? = nil) -> WorkoutDraft.Entry {
        workoutBuilder.entry(
            for: planned, exercise: exercise, sets: sets, plan: plan, history: history, loadReduction: loadReduction,
            personal: predictions, now: startedAt)
    }

    private func lastLog(of id: Exercise.ID, machine: Int) -> ExerciseLog? {
        workoutBuilder.breaks.usable(history, plan: plan, now: startedAt).lazy
            .compactMap { $0.exercises.first { $0.exerciseID == id && $0.machineNumber == machine } }.first
    }
}
