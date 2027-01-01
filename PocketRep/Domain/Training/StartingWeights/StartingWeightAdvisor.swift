import Foundation

/// Decides how light a first workout starts and what happens after its first set.
protocol StartingWeightAdvising: Sendable {
    /// The weight to try first. Nil only for exercises without a weight.
    /// - Parameter stepKg: the step of the user's own machine, if it is known.
    func firstWeight(for exercise: Exercise, profile: UserProfile, stepKg: Double?) -> Double?
    /// False when the user has to say first that an empty bar is no problem. A first try must always be able to get lighter.
    func canStart(_ exercise: Exercise, profile: UserProfile) -> Bool
    /// How many recent workouts count for `isReadyForBar`.
    var workoutsBeforeBarbell: Int { get }
    /// - Parameter lifted: the whole weight moved in each of the last workouts of the dumbbell version.
    func isReadyForBar(lifted: [Double], bar: LoadType) -> Bool
    /// The next set after the user's answer.
    func adjust(_ set: SetLog, answer: FirstSetAnswer, steps: WeightSteps) -> SetLog
}

struct StartingWeightAdvisor: StartingWeightAdvising {
    private static let repsInsteadOfOneWeightStep = 2
    /// Without the table: the help for a first try, as a share of body weight.
    private static let largestAssistanceShareOfBodyWeight = 0.85

    let rules: StartingWeightRules
    /// Nil when the file cannot be read. Then every exercise starts with the lowest setting of its equipment.
    let table: StartingWeightTable?
    private let estimator = EmptyBarRules()

    init(rules: StartingWeightRules, table: StartingWeightTable?) {
        self.rules = rules
        self.table = table
    }

    func firstWeight(for exercise: Exercise, profile: UserProfile, stepKg: Double?) -> Double? {
        guard profile.weightUnit == .pounds else { return firstWeightInKilograms(for: exercise, profile: profile, stepKg: stepKg) }
        // The table is in kilograms. Its weight moves to the nearest one the gym has.
        let steps = WeightSteps(exercise, step: stepKg, bodyWeightKg: profile.weightKg, unit: .pounds)
        return firstWeightInKilograms(for: exercise, profile: profile, stepKg: nil).map {
            $0 > 0 ? max(steps.nearest($0), steps.lowestToLift) : $0
        }
    }

    private func firstWeightInKilograms(for exercise: Exercise, profile: UserProfile, stepKg: Double?) -> Double? {
        guard exercise.usesWeight else { return nil }
        let isLowest = exercise.isChoice(for: profile.limitations)
        if let weight = table?.weight(for: exercise.id, person: .init(profile), stepKg: stepKg, isLowest: isLowest) { return weight }
        let equipment = exercise.load.rules, step = stepKg ?? equipment.stepKg
        guard exercise.load != .assistance else {
            return (profile.weightKg * Self.largestAssistanceShareOfBodyWeight / step).rounded(.down) * step
        }
        switch equipment.equipment {
        case .dumbbells: return equipment.lowestToLiftKg
        default: return equipment.entry == .perSide ? 0 : max(equipment.lightestKg ?? 0, step)
        }
    }

    var workoutsBeforeBarbell: Int { rules.barbellOffer.workouts }

    func isReadyForBar(lifted: [Double], bar: LoadType) -> Bool {
        guard let empty = bar.rules.emptyBarKg, lifted.count >= workoutsBeforeBarbell else { return false }
        return lifted.allSatisfy { $0 >= empty * rules.barbellOffer.shareOfEmptyBar }
    }

    func canStart(_ exercise: Exercise, profile: UserProfile) -> Bool {
        let equipment = exercise.load.rules(in: profile.weightUnit)
        guard let bar = equipment.emptyBarKg else { return true }
        let least = bar + equipment.stepKg
        let estimate = (estimator.load(for: exercise, profile: profile) ?? 0) * rules.barbellOffer.shareOfEstimate
        return estimate >= least && firstWeight(for: exercise, profile: profile, stepKg: nil) ?? 0 >= least
    }

    func adjust(_ set: SetLog, answer: FirstSetAnswer, steps: WeightSteps) -> SetLog {
        guard let weight = set.weightKg, let action = rules.afterFirstSet.first(where: { $0.firstSetAnswer == answer })?.action else {
            return set
        }
        switch action {
        case .keep: return set
        case .lower:
            // At the lowest setting only the repetitions can go down.
            return steps.canGetEasier(from: weight)
                ? SetLog(count: set.count, weightKg: steps.easier(weight))
                : SetLog(count: max(set.count - Self.repsInsteadOfOneWeightStep, 1), weightKg: weight)
        case .raiseOneStep: return raised(set, weight, by: 1, steps)
        case .raiseToCap:
            return raised(
                set, weight,
                by: max(Int((weight * Self.largestRaiseAfterFirstSetAsShareOfWeight / steps.size(at: weight)).rounded(.down)), 1), steps)
        }
    }

    /// Of the weight at once, after the first set of a new exercise.
    private static let largestRaiseAfterFirstSetAsShareOfWeight = 0.1

    /// If even one step of a dumbbell or bar is above the cap, more reps come before more weight.
    /// On a machine the user is still looking for the right plate, so one step is always possible.
    private func raised(_ set: SetLog, _ weight: Double, by count: Int, _ steps: WeightSteps) -> SetLog {
        let heavier = steps.harder(weight, by: steps.isHelp ? 1 : count)
        return steps.canGetHarder(from: weight)
            && (steps.isMachine
                || heavier - weight <= weight * Self.largestRaiseAfterFirstSetAsShareOfWeight
                    + WorkoutConstants.roundingToleranceForWeightsInKg)
            ? SetLog(count: set.count, weightKg: heavier) : SetLog(count: set.count + Self.repsInsteadOfOneWeightStep, weightKg: weight)
    }
}
