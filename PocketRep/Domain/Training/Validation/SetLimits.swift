/// How far one tap changes a set, and where it stops.
enum SetLimits {
    /// The first tap up on an empty weight is the first plate. An empty weight cannot go down.
    static func weight(_ weight: Double?, up: Bool, steps: WeightSteps) -> Double? {
        guard weight != nil || up else { return nil }
        let isMore = up != steps.isHelp
        return (isMore ? steps.harder(weight ?? 0) : steps.easier(weight ?? 0)).clamped(
            to: steps.lightest...WorkoutConstants.heaviestWeightThatCanBeEnteredInKg)
    }

    /// A typed weight. Any number the equipment could have is fine, also between two steps.
    static func entered(_ weight: Double, steps: WeightSteps) -> Double {
        let most = WorkoutConstants.heaviestWeightThatCanBeEnteredInKg
        return weight.clamped(to: min(steps.lightest, most)...most)
    }

    static func entered(_ count: Int) -> Int { count.clamped(to: WorkoutConstants.allowedRepsOrSecondsPerSet) }

    static func count(_ count: Int, up: Bool, isTimed: Bool) -> Int {
        let step = isTimed ? WorkoutConstants.secondsChangedPerTap : 1
        return (count + (up ? step : -step)).clamped(to: WorkoutConstants.allowedRepsOrSecondsPerSet)
    }
}
