import Foundation

/// Learns from the log of one person how their strength changes, and predicts how many repetitions a load allows.
/// It stores nothing. Every prediction reads the whole log again, so a corrected set always counts.
public struct PersonalAbilityModel: Sendable {
    public struct Settings: Sendable {
        /// Keeps the coefficients small while there is little evidence. Chosen on the fit20 logs.
        public var pullTowardsZero = 20.0
        /// How much of the earlier evidence for the coefficients each new record leaves.
        public var shareOfEvidenceKept = 0.98
        /// The same for the errors the model is judged by. It lets the model fall silent again.
        public var shareOfErrorsKept = 0.95
        /// Chosen on the fit20 logs.
        public var comparedPredictionsBeforeUse = 9
        /// Against the last known strength, on the logarithmic scale.
        public var largestPredictedChange = 0.1
        /// A larger change is learned as this one, so one odd day does not decide.
        public var largestLearnedChange = 0.2
        public var daysWithoutTrainingBeforeSilence = 14.0

        public init() {}
    }

    private let settings: Settings

    public init(settings: Settings = Settings()) { self.settings = settings }

    /// - Parameters:
    ///   - history: in any order. Records from the asked date on are ignored.
    ///   - isEasyWeek: the model stays silent in an easier week.
    /// - Returns: nil when nothing is known about the series.
    public func prediction(history: [AbilityRecord], series: String, load: Double, on date: Date, isEasyWeek: Bool) -> AbilityPrediction? {
        guard load.isFinite, load > 0 else { return nil }
        let evidence = evidence(from: history.filter { $0.date < date })
        guard let last = evidence.lastResults[series] else { return nil }
        let days = date.timeIntervalSince(last.date) / PredictionConstants.secondsPerDay
        let strength = expectedStrength(after: last, days: days, evidence: evidence)
        let isSilent = isEasyWeek || days >= settings.daysWithoutTrainingBeforeSilence
        return AbilityPrediction(
            repsToLimit: Self.reps(strength: strength, load: load), mayBeUsed: isProven(evidence) && !isSilent,
            comparedPredictions: evidence.comparedPredictions)
    }

    // MARK: Learning

    private struct LastResult {
        let date: Date
        /// On the logarithmic scale.
        let strength: Double
        let repsAbovePlan: Double
        let recordCount: Int
    }

    private struct Evidence {
        var lastResults: [String: LastResult] = [:]
        var equations: LinearEquations
        var modelError = 0.0
        /// Of the simple guess that the strength stays the same.
        var unchangedStrengthError = 0.0
        var comparedPredictions = 0
    }

    /// Better than the simple guess, and often enough.
    private func isProven(_ evidence: Evidence) -> Bool {
        evidence.comparedPredictions >= settings.comparedPredictionsBeforeUse && evidence.modelError < evidence.unchangedStrengthError
    }

    private func evidence(from history: [AbilityRecord]) -> Evidence {
        var evidence = Evidence(equations: LinearEquations(size: Self.inputCount, diagonal: settings.pullTowardsZero))
        for record in history.sorted(by: { ($0.date, $0.series) < ($1.date, $1.series) }) {
            guard let repsToLimit = Self.knownRepsToLimit(record), record.load.isFinite, record.load > 0 else { continue }
            let strength = log(record.load * (1 + repsToLimit / PredictionConstants.epleyRepsPerDoubledLoad))
            let last = evidence.lastResults[record.series]
            if let last { compare(record, strength: strength, with: last, in: &evidence) }
            evidence.lastResults[record.series] = LastResult(
                date: record.date, strength: strength, repsAbovePlan: repsToLimit - Double(record.plannedReps),
                recordCount: (last?.recordCount ?? 0) + 1)
        }
        return evidence
    }

    private func compare(_ record: AbilityRecord, strength: Double, with last: LastResult, in evidence: inout Evidence) {
        let days = record.date.timeIntervalSince(last.date) / PredictionConstants.secondsPerDay
        guard days < settings.daysWithoutTrainingBeforeSilence, !record.isEasyWeek else { return }
        let expected = expectedStrength(after: last, days: days, evidence: evidence)
        evidence.unchangedStrengthError = settings.shareOfErrorsKept * evidence.unchangedStrengthError + abs(strength - last.strength)
        evidence.modelError = settings.shareOfErrorsKept * evidence.modelError + abs(strength - expected)
        evidence.comparedPredictions += 1
        let change = min(max(strength - last.strength, -settings.largestLearnedChange), settings.largestLearnedChange)
        evidence.equations.learn(
            Self.inputs(after: last, days: days), result: change, shareKept: settings.shareOfEvidenceKept,
            pullTowardsZero: settings.pullTowardsZero)
    }

    /// Nil when the set only shows that at least so many were possible.
    private static func knownRepsToLimit(_ record: AbilityRecord) -> Double? {
        guard record.reps > 0 else { return nil }
        if record.isFailed { return min(Double(record.reps), PredictionConstants.mostPredictedReps) }
        guard let repsInReserve = record.repsInReserve, PredictionConstants.knownRepsInReserve.contains(repsInReserve) else { return nil }
        return min(Double(record.reps + repsInReserve), PredictionConstants.mostPredictedReps)
    }

    // MARK: Predicting

    private static let inputCount = 4

    private static func inputs(after last: LastResult, days: Double) -> [Double] {
        let longestPause = PredictionConstants.longestPauseInWeeks
        return [
            1, 1 / Double(last.recordCount), last.repsAbovePlan / PredictionConstants.repsAbovePlanPerUnit,
            min(days / PredictionConstants.daysPerWeek, longestPause) / longestPause,
        ]
    }

    private func expectedStrength(after last: LastResult, days: Double, evidence: Evidence) -> Double {
        let change = zip(evidence.equations.solution(), Self.inputs(after: last, days: days)).reduce(0) { sum, pair in sum + pair.0 * pair.1
        }
        return last.strength + min(max(change, -settings.largestPredictedChange), settings.largestPredictedChange)
    }

    private static func reps(strength: Double, load: Double) -> Double {
        min(max(PredictionConstants.epleyRepsPerDoubledLoad * (exp(strength) / load - 1), 0), PredictionConstants.mostPredictedReps)
    }
}
