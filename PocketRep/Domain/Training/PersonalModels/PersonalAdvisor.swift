import Foundation

/// Asks the model what it expects at the weights the rules have chosen. The answers are kept beside the results and change nothing.
struct PersonalAdvisor: Sendable {
    struct Question: Sendable {
        let exercise: Exercise
        let machine: Int
        let weightSuggestion: WeightSuggestion
        let bodyWeightKg: Double
    }

    let predictor: any StrengthPredicting
    let log: StrengthLog
    var checksNeeded: Int { predictor.comparedPredictionsBeforeUse }

    func predictions(_ questions: [Question], history: [WorkoutLog], isEasy: Bool, now: Date) -> PersonalPredictions {
        let records = log.records(history)
        var bySeries: [String: RecordedPrediction] = [:]
        for question in questions {
            guard let weight = question.weightSuggestion.weightKg,
                let load = log.load(weight, of: question.exercise, bodyWeightKg: question.bodyWeightKg)
            else { continue }
            let series = StrengthLog.series(question.exercise.id, machine: question.machine)
            guard let answer = predictor.prediction(records: records, series: series, loadKg: load, on: now, isEasyWeek: isEasy) else {
                continue
            }
            bySeries[series] = RecordedPrediction(
                weightKg: weight, repsToLimit: answer.repsToLimit, mayBeUsed: answer.mayBeUsed, outcomes: answer.comparedPredictions)
        }
        return PersonalPredictions(status: status(records), bySeries: bySeries)
    }

    /// Asked right after the newest set with a known limit, where neither a break nor an easy week keeps the model silent.
    private func status(_ records: [StrengthRecord]) -> PersonalStatus {
        guard let last = records.last(where: { $0.repsInReserve != nil || $0.isFailed }),
            let answer = predictor.prediction(
                records: records, series: last.series, loadKg: last.loadKg, on: last.date.addingTimeInterval(1), isEasyWeek: false)
        else { return .learning(checked: 0) }
        if answer.comparedPredictions < checksNeeded { return .learning(checked: answer.comparedPredictions) }
        return answer.mayBeUsed ? .moreAccurate : .notBetter
    }
}
