import Foundation

/// What to aim for next time, and why. The numbers are those of the middle set.
struct WeightSuggestion: Hashable, Sendable {
    enum Reason: Hashable, Sendable, CaseIterable {
        case firstTime, emptyBar, lessHelp, moreHelp, addWeight, addReps, onceMore, easyReturn, afterBreak, easierToday, tryAgain,
            lowerWeight, feltHard, lighterWeek, atTheTop, lighterStart
    }

    var count: Int
    let weightKg: Double?
    let reason: Reason
    var mode = SetMode.hold
    /// Added to every set, because the next weight is a big jump.
    var extraReps = 0
    /// Every set with its own weight and repetitions, the warm-up first.
    var sets: [PlannedSet] = []

    /// After half a year old numbers are no goal any more, but still a limit.
    func noHarder(than recordedKg: Double, isHelp: Bool) -> WeightSuggestion {
        guard let weightKg else { return self }
        return with(weightKg: isHelp ? max(weightKg, recordedKg) : min(weightKg, recordedKg), reason: reason)
    }

    /// Never above any of them, in weight or in repetitions.
    func easiest(with others: [WeightSuggestion], isHelp: Bool) -> WeightSuggestion {
        guard !others.isEmpty else { return self }
        let all = [self] + others, weights = all.compactMap(\.weightKg)
        let weight = isHelp ? weights.max() : weights.min()
        var easiest = WeightSuggestion(
            count: all.map(\.count).min() ?? count, weightKg: weight, reason: others.first { $0.weightKg == weight }?.reason ?? reason)
        easiest.extraReps = all.map(\.extraReps).min() ?? 0
        return easiest
    }

    func with(weightKg: Double?, reason: Reason) -> WeightSuggestion {
        var copy = WeightSuggestion(count: count, weightKg: weightKg, reason: reason)
        (copy.mode, copy.extraReps) = (mode, extraReps)
        return copy
    }
}
