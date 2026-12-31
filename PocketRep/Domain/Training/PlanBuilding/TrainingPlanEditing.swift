import Foundation

/// Changes to a plan that already exists. Every change follows the same safety rules as a new plan.
protocol TrainingPlanEditing: Sendable {
    /// Brings a saved plan up to the current rules.
    /// - Parameter done: exercises with results. They stay, because the real weights are known.
    func updated(_ plan: TrainingPlan, keeping done: Set<Exercise.ID>) -> TrainingPlan
    /// False when this version of the app would have to change the plan to make it safe.
    func canRun(_ plan: TrainingPlan, history: [WorkoutLog]) -> Bool
    /// The next block with the same exercises, and one more where the user wants to focus.
    func startingNextBlock(_ plan: TrainingPlan) -> TrainingPlan
    /// The next block with what the user accepted. All of it is one change, so it can be undone together.
    func startingNextBlock(_ plan: TrainingPlan, with answer: NewBlockAnswer, history: [WorkoutLog], on date: Date) -> TrainingPlan
    /// Applies changes together. Nil when the result would break a rule or change nothing.
    func changing(_ changes: [PlanChange], in plan: TrainingPlan, history: [WorkoutLog], on date: Date) -> TrainingPlan?
    /// True in the first weeks of a new lifter, when no muscle gets an extra exercise.
    func isStarting(_ plan: TrainingPlan) -> Bool
    /// Takes back the newest change.
    func undoing(in plan: TrainingPlan) -> TrainingPlan
    /// Exercises for small muscles that can be added to one workout.
    func extras(for plan: TrainingPlan) -> [Exercise]
    func prescribed(_ exercise: Exercise, in plan: TrainingPlan) -> PlannedExercise
    /// Sets the step of the machine in use.
    func settingStep(_ step: Double, for id: Exercise.ID, in plan: TrainingPlan) -> TrainingPlan
    /// Says which setting of the machine in use is the last one. Nil when there is more after all.
    func settingHeaviest(_ weight: Double?, for id: Exercise.ID, in plan: TrainingPlan) -> TrainingPlan
    /// - Parameter number: a machine used before, or nil for a new one.
    func selectingMachine(_ number: Int?, for id: Exercise.ID, in plan: TrainingPlan) -> TrainingPlan
    /// Barbell exercises the user can be asked about now.
    func emptyBarQuestions(for plan: TrainingPlan, history: [WorkoutLog]) -> [EmptyBarQuestion]
    /// Stores the answers and puts confirmed barbell exercises into the plan.
    func answering(_ answers: [Exercise.ID: Bool], in plan: TrainingPlan, history: [WorkoutLog]) -> TrainingPlan
    /// - Parameter hurts: the exercise hurts, so another movement is wanted where there is one.
    func alternatives(to id: Exercise.ID, onDay day: TrainingDay.ID, in plan: TrainingPlan, history: [WorkoutLog], hurts: Bool)
        -> [SwapOption]
    func replacing(_ id: Exercise.ID, with new: Exercise.ID, onDay day: TrainingDay.ID, in plan: TrainingPlan) -> TrainingPlan
}
