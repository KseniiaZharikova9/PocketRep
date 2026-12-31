import Foundation

/// One set of the log in the form a prediction needs.
struct StrengthRecord: Equatable, Sendable {
    /// The exercise together with the machine.
    let series: String
    let date: Date
    /// The weight that is moved. With an assisting machine: the body weight without the help.
    let loadKg: Double
    let reps: Int
    let plannedReps: Int
    /// Nil when it is not known, or too far from the limit to say anything exact.
    let repsInReserve: Int?
    let isFailed: Bool
    let isEasyWeek: Bool
}

struct StrengthPrediction: Equatable, Sendable {
    let repsToLimit: Double
    let mayBeUsed: Bool
    /// How many earlier predictions could be compared with a result.
    let comparedPredictions: Int
}

/// Predicts from the log how many repetitions a weight allows. The answer is only kept and compared with the result.
protocol StrengthPredicting: Sendable {
    var comparedPredictionsBeforeUse: Int { get }
    func prediction(records: [StrengthRecord], series: String, loadKg: Double, on date: Date, isEasyWeek: Bool) -> StrengthPrediction?
}
