import Foundation

/// One exercise of the workout in progress, with everything the screen shows about it.
struct WorkoutEntry: Identifiable {
    let planned: PlannedExercise
    let exercise: Exercise
    /// The warm-up first.
    let sets: [WorkoutDraft.Row]
    let last: ExerciseLog?
    let weightSuggestion: WeightSuggestion
    let firstSetAnswer: FirstSetAnswer?
    let machine: Int
    let steps: WeightSteps

    var id: Exercise.ID { exercise.id }
    /// Once: before the first set of the first workout.
    var showsSpotterAdvice: Bool { exercise.needsSpotter && last == nil && doneCount == 0 }
    /// The sets that count.
    var working: [WorkoutDraft.Row] { sets.filter { !$0.isWarmUp } }
    var doneCount: Int { working.count(where: \.isDone) }
    var isDone: Bool { doneCount == working.count }
    var isBegun: Bool { sets.contains(where: \.isDone) }
    /// The set that decides how the weight goes on.
    var middle: WorkoutDraft.Row? { sets.first { $0.role == .middle } }
}
