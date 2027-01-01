import Foundation

/// Shown next to a change, or instead of one.
enum AdjustNote: Hashable, Sendable {
    case restNow, pain, alreadyDone, alreadyProtected, noEffect, notPossible, noHeavier, nothingToLower, setDuringWorkout
    /// Another day of the plan trains it.
    case trainedLater(day: TrainingDay.ID)
    case firstSetTells, easyOnPurpose, harderExercise, fewerReps, shorterRest, oneExerciseLeft
    case thighsGetLess, careful, noOtherExercise
    case focusTooEarly, focusNotInWeek, focusFull
}

enum AdjustResult: Equatable, Sendable {
    /// Shown first, applied only when the user agrees.
    case propose(PlanProposal)
    case say(AdjustNote)
}
