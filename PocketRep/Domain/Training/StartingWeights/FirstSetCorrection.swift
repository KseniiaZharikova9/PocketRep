import Foundation

/// Corrects the sets to come after the first set of a new exercise. They get harder only when that set shows that they will succeed.
struct FirstSetCorrection: Sendable {
    let starting: any StartingWeightAdvising
    let scheme: SetScheme

    /// A planned set after the user's answer. The same set where it stays as planned.
    /// - Parameter done: the first set as it was really done.
    func corrected(_ planned: SetLog, after done: SetLog, answer: FirstSetAnswer, steps: WeightSteps) -> SetLog {
        let wanted = starting.adjust(planned, answer: answer, steps: steps)
        guard isHarder(wanted, than: planned, steps) else { return wanted }
        let oneStep = starting.adjust(planned, answer: .fourToFive, steps: steps)
        return [wanted, oneStep].first { isProven($0, by: done, answer: answer, steps) } ?? planned
    }

    private func isHarder(_ set: SetLog, than other: SetLog, _ steps: WeightSteps) -> Bool {
        set.count > other.count || isHeavier(set, than: other, steps)
    }

    private func isHeavier(_ set: SetLog, than other: SetLog, _ steps: WeightSteps) -> Bool {
        guard let weight = set.weightKg, let otherWeight = other.weightKg else { return false }
        return steps.isHelp ? weight < otherWeight : weight > otherWeight
    }

    /// Counts only the repetitions that the answer promises for sure. From an empty machine nothing can be worked out, so the answer decides.
    private func isProven(_ set: SetLog, by done: SetLog, answer: FirstSetAnswer, _ steps: WeightSteps) -> Bool {
        let possible = done.count + answer.fewestRepsLeft
        guard isHeavier(set, than: done, steps) else { return possible >= set.count }
        guard let from = done.weightKg, let to = set.weightKg, let share = steps.share(from: from, to: to) else { return true }
        return possible >= scheme.repsNeeded(for: set.count, stepShare: share)
    }
}
