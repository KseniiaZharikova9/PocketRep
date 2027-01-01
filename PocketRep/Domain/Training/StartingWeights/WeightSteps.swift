/// The weights the equipment really has, one step after the other.
struct WeightSteps: Sendable {
    static let halfOfOneStep = 0.5

    let step: Double
    let lightest: Double
    /// Below it, the movement is done without a weight.
    let lowestToLift: Double
    let isMachine: Bool
    let isHelp: Bool
    /// The last plate of the user's own machine, if it is known.
    let heaviest: Double?
    private let coarse: LoadRules.Coarse?
    private let isLightOnly: Bool
    private let unit: WeightUnit
    /// Only where the weight helps: what is lifted is the body without the help.
    private let bodyWeightKg: Double?

    /// - Parameter step: the step of the user's own machine, if it is known.
    init(
        _ exercise: Exercise, step: Double? = nil, heaviest: Double? = nil, bodyWeightKg: Double? = nil, unit: WeightUnit = .kilograms
    ) {
        self.init(
            exercise.load, step: step, heaviest: heaviest, isLightOnly: exercise.isLightOnly, bodyWeightKg: bodyWeightKg, unit: unit)
    }

    init(
        _ load: LoadType, step: Double? = nil, heaviest: Double? = nil, isLightOnly: Bool = false, bodyWeightKg: Double? = nil,
        unit: WeightUnit = .kilograms
    ) {
        let rules = load.rules(in: unit)
        // A step that was set while the app used the other unit says nothing about this one.
        self.step = step.flatMap { unit.isMarked($0) ? $0 : nil } ?? rules.stepKg
        self.unit = unit
        lightest = rules.lightestKg ?? self.step
        lowestToLift = rules.lowestToLiftKg ?? lightest
        isMachine = rules.isMachine
        isHelp = rules.entry == .help
        coarse = rules.coarse
        self.heaviest = heaviest
        self.isLightOnly = isLightOnly
        self.bodyWeightKg = bodyWeightKg
    }

    /// How much more is really lifted with the next weight, as a share. Nil when that is not known, or when nothing is lifted yet.
    func share(from weight: Double, to next: Double) -> Double? {
        guard let lifted = isHelp ? bodyWeightKg.map({ $0 - weight }) : weight, lifted > 0 else { return nil }
        return abs(next - weight) / lifted
    }

    func canGetHarder(from weight: Double) -> Bool { !isLightOnly && !isAtTheEnd(weight) }
    /// No help is left, or no plate.
    func isAtTheEnd(_ weight: Double) -> Bool {
        isHelp ? weight <= 0 : heaviest.map { weight >= $0 - WorkoutConstants.roundingToleranceForWeightsInKg } ?? false
    }
    /// False at the lowest setting. More help is always possible.
    func canGetEasier(from weight: Double) -> Bool { isHelp || weight > lowestToLift + WorkoutConstants.roundingToleranceForWeightsInKg }

    func harder(_ weight: Double, by count: Int = 1) -> Double {
        (0..<count).reduce(weight) { weight, _ in isHelp ? max(below(weight), 0) : min(above(weight), max(heaviest ?? .infinity, weight)) }
    }

    func easier(_ weight: Double, by count: Int = 1) -> Double {
        (0..<count).reduce(weight) { weight, _ in isHelp ? above(weight) : max(below(weight), min(lightest, weight)) }
    }

    /// To build up again: this share less is lifted, on the nearest real step. Nil where one step is too big or not there.
    func restart(from weight: Double, lighterBy share: Double, largestDown: Double) -> Double? {
        let lifted = isHelp ? (bodyWeightKg ?? 0) - weight : weight
        guard lifted > 0, canGetEasier(from: weight) else { return nil }
        let aimed = nearest(isHelp ? weight + lifted * share : weight * (1 - share)), step = easier(weight)
        let next = isHelp ? max(aimed, step) : min(aimed, step)
        let isSmallEnough = abs(next - weight) <= lifted * largestDown + WorkoutConstants.roundingToleranceForWeightsInKg
        return isSmallEnough && (isHelp || next >= lowestToLift - WorkoutConstants.roundingToleranceForWeightsInKg) ? next : nil
    }

    /// The size of a step where this weight is.
    func size(at weight: Double) -> Double {
        coarse.map { weight > $0.fromKg + WorkoutConstants.roundingToleranceForWeightsInKg ? $0.stepKg : step } ?? step
    }
    /// The next weight is farther away than the last one was.
    func getsCoarser(after weight: Double) -> Bool {
        above(weight) - weight > size(at: weight) + WorkoutConstants.roundingToleranceForWeightsInKg
    }

    /// The same weight where the gym has it. Otherwise the nearest easier one, such as after a change of the unit.
    func marked(_ weight: Double) -> Double {
        guard !unit.isMarked(weight) else { return weight }
        return isHelp ? above(weight) : max(roundedDown(weight), lowestToLift)
    }

    /// The heavier one when two are equally near.
    func nearest(_ weight: Double) -> Double {
        onGrid(weight) { ($0 + Self.halfOfOneStep + WorkoutConstants.roundingToleranceForWeightsInKg).rounded(.down) }
    }

    /// For the first workouts after a break. Rounded to the lighter side, and never above the old weight.
    func eased(_ weight: Double, share: Double) -> Double {
        guard share < 1 else { return weight }
        if isHelp { return ((weight / share) / step - WorkoutConstants.roundingToleranceForWeightsInKg).rounded(.up) * step }
        return min(
            max(onGrid(weight * share) { ($0 + WorkoutConstants.roundingToleranceForWeightsInKg).rounded(.down) }, lowestToLift), weight)
    }

    /// After an illness: the step nearest to the asked share, and lighter than before where there is one. Between two equal ones the lighter.
    func easedToNearest(_ weight: Double, share: Double) -> Double {
        guard share < 1 else { return weight }
        if isHelp { return max((weight / share / step).rounded() * step, weight + step) }
        let nearest = onGrid(weight * share) { ($0 - Self.halfOfOneStep - WorkoutConstants.roundingToleranceForWeightsInKg).rounded(.up) }
        return max(min(nearest, easier(weight)), min(lowestToLift, weight))
    }

    private func above(_ weight: Double) -> Double {
        let next = onGrid(weight) { ($0 + WorkoutConstants.roundingToleranceForWeightsInKg).rounded(.down) + 1 }
        // The first one of the larger steps is measured from where they begin.
        guard let coarse, weight >= coarse.fromKg - WorkoutConstants.roundingToleranceForWeightsInKg else { return next }
        return coarse.fromKg
            + (((weight - coarse.fromKg) / coarse.stepKg + WorkoutConstants.roundingToleranceForWeightsInKg).rounded(.down) + 1)
            * coarse.stepKg
    }

    private func below(_ weight: Double) -> Double {
        onGrid(weight) { ($0 - WorkoutConstants.roundingToleranceForWeightsInKg).rounded(.up) - 1 }
    }

    /// Small steps are counted from zero, larger ones from where they begin.
    /// The heaviest real weight that is not above this one.
    func roundedDown(_ weight: Double) -> Double {
        onGrid(weight) { ($0 + WorkoutConstants.roundingToleranceForWeightsInKg).rounded(.down) }
    }

    private func onGrid(_ weight: Double, _ round: (Double) -> Double) -> Double {
        guard let coarse, weight > coarse.fromKg + WorkoutConstants.roundingToleranceForWeightsInKg else {
            return unit.exact(round(weight / step) * step)
        }
        return unit.exact(coarse.fromKg + round((weight - coarse.fromKg) / coarse.stepKg) * coarse.stepKg)
    }
}
