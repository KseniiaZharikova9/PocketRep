/// What the user can do with a workout from the Lock Screen and the Dynamic Island.
enum WorkoutCommand: Codable, Hashable, Sendable {
    case startWalk, finishWalk, skipWalk
    case completeSet, nextExercise
    case extendRest, skipRest
    case pause, resume
    case finishWorkout
    /// The raw value of a `FirstSetAnswer`.
    case answerFirstSet(String)
    /// The raw value of a `RepsInReserveAnswer`.
    case answerRepsInReserve(Int)
}
