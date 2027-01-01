/// Which of two sets of one exercise was better.
struct SetRanking: Sendable {
    enum Rule: Sendable {
        /// The weight decides first, then the repetitions.
        case heaviest
        /// Weight and repetitions count together, so a little more weight for far fewer repetitions is not better.
        case strongest
    }

    private let rule: Rule
    private let isHelp: Bool
    private let isTimed: Bool
    /// One number for all sets, so a change of the body alone is no progress. Only needed where the weight helps.
    private let bodyWeightKg: Double?

    init(_ rule: Rule, of exercise: Exercise, bodyWeightKg: Double?) {
        self.rule = rule
        isHelp = exercise.load == .assistance
        isTimed = exercise.isTimed
        self.bodyWeightKg = bodyWeightKg
    }

    func isBetter(_ set: SetLog, than other: SetLog) -> Bool {
        guard rule == .strongest, let maximum = maximumKg(set), let before = maximumKg(other) else {
            return set.isBetter(than: other, isHelp: isHelp)
        }
        return maximum > before + WorkoutConstants.roundingToleranceForWeightsInKg
    }

    func best(of sets: [SetLog]) -> SetLog? { sets.max { isBetter($1, than: $0) } }

    /// Nil where it cannot be estimated: for seconds, without a weight, and with more help than the body weighs.
    private func maximumKg(_ set: SetLog) -> Double? {
        guard !isTimed, let weightKg = set.weightKg, let lifted = isHelp ? bodyWeightKg.map({ $0 - weightKg }) : weightKg, lifted > 0
        else { return nil }
        return StrengthEstimate.maximumKg(liftedKg: lifted, reps: set.count)
    }
}
