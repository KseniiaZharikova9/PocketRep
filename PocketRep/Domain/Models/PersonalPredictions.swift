import Foundation

/// How good the predictions of the small model are so far. They never change a weight.
enum PersonalStatus: Equatable, Sendable {
    case learning(checked: Int)
    case notBetter
    case moreAccurate
}

/// Everything the small model expects of the weights in the plan.
struct PersonalPredictions: Equatable, Sendable {
    static let none = PersonalPredictions(status: .learning(checked: 0), bySeries: [:])

    let status: PersonalStatus
    let bySeries: [String: RecordedPrediction]

    /// The answers are out of date after a new result. What the model has proved so far is not.
    var withoutAnswers: PersonalPredictions { PersonalPredictions(status: status, bySeries: [:]) }

    subscript(id: Exercise.ID, machine: Int) -> RecordedPrediction? { bySeries[StrengthLog.series(id, machine: machine)] }
}
