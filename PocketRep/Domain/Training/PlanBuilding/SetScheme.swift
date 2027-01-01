import Foundation

/// The weight and repetitions of every set, from SetSchemes.json. Plain rules, not a model.
struct SetScheme: Decodable, Sendable {
    /// The first, the middle and the last set.
    static let numberOfSetRoles = 3
    /// A larger share would no longer be a small step.
    private static let largestStepUpAccepted = 0.25

    struct Reps: Decodable, Sendable {
        /// First, middle and last set.
        let rising: [Int]
        let hold: [Int]
        /// Nil for the usual ones.
        var exercises: Set<Exercise.ID>?

        /// The same rows with a last set that is not shorter than this. The sets before it stay longer than it.
        func lastSet(atLeast fewest: Int) -> Reps {
            func raised(_ row: [Int]) -> [Int] { row.enumerated().map { max($1, fewest + row.count - 1 - $0) } }
            return Reps(rising: raised(rising), hold: raised(hold), exercises: exercises)
        }
    }

    struct RepsByKind: Decodable, Sendable {
        let compound: Reps
        let strengthGoalBarbell: Reps
        let smallMuscle: Reps
        var all: [Reps] { [compound, strengthGoalBarbell, smallMuscle] }
    }

    struct Older: Decodable, Sendable {
        let fromAge: Int
        let lastSetReps: Int
    }

    struct WarmUp: Decodable, Sendable {
        /// Of the first working set.
        let share: Double
        let reps: Int
        let repsWithHelp: Int
        let stepsOfMoreHelp: Int
        /// Of the target, where there is no weight to lower.
        let shareWithoutWeight: Double
    }

    struct Steps: Decodable, Sendable {
        let aim: Double
        let largestUp: Double
        let largestDown: Double
    }

    struct Progression: Decodable, Sendable {
        let fewestRepsInReserve: Int
        let workouts: Int
        /// When the last set asked for less than the middle one, and nobody said that more was possible.
        let moreWorkoutsWithoutProof: Int
        let missedReps: Int
        let missedWorkouts: Int
        let addedReps: Int
        let mostReps: Int
        let mostRepsOfSmallMuscles: Int
        let firstRisingWeekOfBeginners: Int

        private enum CodingKeys: String, CodingKey {
            case workouts, moreWorkoutsWithoutProof, missedReps, missedWorkouts, addedReps, mostReps, mostRepsOfSmallMuscles
            case firstRisingWeekOfBeginners
            case fewestRepsInReserve = "repsLeft"
        }
    }

    struct TimeLimit: Decodable, Sendable {
        let minutes: Int
        let exercises: Int
        /// Less rest between the sets.
        let isShort: Bool
    }

    /// How many sets count in every workout, without the warm-up.
    let workingSets: Int
    let reps: RepsByKind
    /// One number for each set of an easier workout.
    let easierReps: [Int]
    let older: Older
    let warmUp: WarmUp
    let steps: Steps
    let progression: Progression
    let timeLimits: [TimeLimit]
    let mostExercisesOfBeginners: Int
    let sources: [URL]?
}

extension SetScheme {
    /// Used when the file cannot be read: the same weight in every set, and nothing gets heavier by itself.
    static let careful: SetScheme = {
        let same = Reps(rising: [12, 10, 8], hold: [12, 10, 8])
        return SetScheme(
            workingSets: 3, reps: RepsByKind(compound: same, strengthGoalBarbell: same, smallMuscle: same), easierReps: [10, 10, 10],
            older: Older(fromAge: 65, lastSetReps: 8),
            warmUp: WarmUp(share: 0, reps: 10, repsWithHelp: 8, stepsOfMoreHelp: 2, shareWithoutWeight: 0.6),
            steps: Steps(aim: 0.1, largestUp: 0, largestDown: 0.35),
            progression: Progression(
                fewestRepsInReserve: 2, workouts: 2, moreWorkoutsWithoutProof: 2, missedReps: 2, missedWorkouts: 2, addedReps: 1,
                mostReps: 15, mostRepsOfSmallMuscles: 20, firstRisingWeekOfBeginners: 3),
            timeLimits: [], mostExercisesOfBeginners: 5, sources: nil)
    }()

    private enum CodingKeys: String, CodingKey {
        case workingSets, reps, easierReps, older, warmUp, steps, progression, timeLimits, mostExercisesOfBeginners, sources
    }

    /// Also refuses numbers that would be unsafe.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        workingSets = try values.decode(Int.self, forKey: .workingSets)
        reps = try values.decode(RepsByKind.self, forKey: .reps)
        easierReps = try values.decode([Int].self, forKey: .easierReps)
        older = try values.decode(Older.self, forKey: .older)
        warmUp = try values.decode(WarmUp.self, forKey: .warmUp)
        steps = try values.decode(Steps.self, forKey: .steps)
        progression = try values.decode(Progression.self, forKey: .progression)
        timeLimits = try values.decode([TimeLimit].self, forKey: .timeLimits).sorted { $0.minutes < $1.minutes }
        mostExercisesOfBeginners = try values.decode(Int.self, forKey: .mostExercisesOfBeginners)
        sources = try values.decodeIfPresent([URL].self, forKey: .sources)
        func refuse(_ key: CodingKeys, _ text: String) -> DecodingError {
            .dataCorruptedError(forKey: key, in: values, debugDescription: text)
        }
        let rows = reps.all.flatMap { [$0.rising, $0.hold] }
        guard rows.allSatisfy({ $0.count == Self.numberOfSetRoles && $0.allSatisfy { $0 > 0 } && zip($0, $0.dropFirst()).allSatisfy(>) })
        else {
            throw refuse(.reps, "Three falling numbers are needed")
        }
        guard !easierReps.isEmpty, easierReps.allSatisfy({ $0 > 0 }) else { throw refuse(.easierReps, "No set left") }
        guard workingSets > 0 else { throw refuse(.workingSets, "No set left") }
        guard 0 < warmUp.share, warmUp.share < 1, 0 < warmUp.shareWithoutWeight, warmUp.shareWithoutWeight < 1, warmUp.reps > 0,
            warmUp.repsWithHelp > 0
        else { throw refuse(.warmUp, "Not lighter than the work") }
        guard 0 < steps.aim, steps.aim <= steps.largestUp, steps.largestUp <= Self.largestStepUpAccepted, 0 < steps.largestDown,
            steps.largestDown < 1
        else { throw refuse(.steps, "Step out of range") }
        guard progression.workouts >= 1, progression.moreWorkoutsWithoutProof >= 0, progression.missedWorkouts >= 1,
            progression.addedReps >= 1
        else {
            throw refuse(.progression, "Too fast")
        }
        guard timeLimits.allSatisfy({ $0.exercises > 0 }), mostExercisesOfBeginners > 0 else {
            throw refuse(.timeLimits, "No exercise left")
        }
    }
}

extension SetScheme {
    /// What decides the repetitions of a person's sets.
    struct Person: Sendable {
        let age: Int
        let goal: Goal
    }

    /// The repetitions of the middle set before any are added.
    func usualReps(of id: Exercise.ID, for person: Person) -> Int { reps(of: id, for: person).hold[1] }

    /// How many repetitions the middle set has to bring, done and left together, before a step this big.
    /// With them the usual repetitions less one are possible at the next weight (Epley). Our own judgement, not from a study.
    /// - Parameter stepShare: how much heavier the next weight is. Nil from an empty machine, where only the most repetitions count.
    func readyReps(usual: Int, stepShare: Double?) -> Int {
        guard let stepShare else { return .max }
        return max(repsNeeded(for: usual - 1, stepShare: stepShare), usual + progression.fewestRepsInReserve)
    }

    /// How many repetitions show that this many are possible at a weight this much heavier.
    func repsNeeded(for reps: Int, stepShare: Double) -> Int {
        let needed =
            Self.repsThatDoubleTheEstimatedMaximum * ((1 + stepShare) * (1 + Double(reps) / Self.repsThatDoubleTheEstimatedMaximum) - 1)
        return Int((needed - Self.roundingToleranceInReps).rounded(.up))
    }

    /// The rule for the heavier last set after this middle set. Nil where the next real step is too big a jump.
    func heavierLastSet(of id: Exercise.ID, after weightKg: Double, person: Person, steps: WeightSteps) -> HeavierLastSet? {
        guard let heavier = heavier(weightKg, steps), let share = steps.share(from: weightKg, to: heavier) else { return nil }
        return HeavierLastSet(
            scheme: self, stepShare: share, reps: reps(of: id, for: person).rising.last ?? 1, isHelp: steps.isHelp)
    }

    /// Epley: the one repetition maximum is the weight times 1 + repetitions / 30.
    private static let repsThatDoubleTheEstimatedMaximum = 30.0
    private static let roundingToleranceInReps = 1e-6

    func mostReps(of id: Exercise.ID) -> Int { isSmall(id) ? progression.mostRepsOfSmallMuscles : progression.mostReps }

    func isSmall(_ id: Exercise.ID) -> Bool { reps.smallMuscle.exercises?.contains(id) == true }

    private func reps(of id: Exercise.ID, for person: Person) -> Reps {
        let usual = usualRows(of: id, for: person)
        return person.age >= older.fromAge ? usual.lastSet(atLeast: older.lastSetReps) : usual
    }

    private func usualRows(of id: Exercise.ID, for person: Person) -> Reps {
        if isSmall(id) { return reps.smallMuscle }
        return person.goal == .strength && reps.strengthGoalBarbell.exercises?.contains(id) == true
            ? reps.strengthGoalBarbell : reps.compound
    }

    /// The nearest number of real steps to the share the scheme aims at.
    private func stepCount(at weightKg: Double, _ steps: WeightSteps) -> Int {
        max(Int((weightKg * self.steps.aim / steps.size(at: weightKg)).rounded()), 1)
    }

    /// One step lighter. The same weight where that would be too big a jump or below the lowest setting.
    func lighter(_ weightKg: Double, _ steps: WeightSteps) -> Double {
        let lighter = steps.easier(weightKg, by: stepCount(at: weightKg, steps))
        guard !steps.isHelp else { return lighter }
        return lighter < steps.lowestToLift
            || weightKg - lighter > weightKg * self.steps.largestDown + WorkoutConstants.roundingToleranceForWeightsInKg
            ? weightKg : lighter
    }

    /// Nil where the next real step is too big a jump, or where there is none.
    private func heavier(_ weightKg: Double, _ steps: WeightSteps) -> Double? {
        let count = stepCount(at: weightKg, steps), heavier = steps.harder(weightKg, by: count)
        return isWithinLimit(steps.share(from: weightKg, to: heavier)) && steps.canGetHarder(from: weightKg) ? heavier : nil
    }

    /// A step of unknown size is too big.
    func isWithinLimit(_ stepShare: Double?) -> Bool {
        stepShare.map { $0 <= steps.largestUp + WorkoutConstants.roundingToleranceForWeightsInKg } ?? false
    }

    /// All sets of an exercise with a weight, the warm-up first.
    /// - Parameters:
    ///   - weightKg: of the middle set, or of every set when the workout is easier.
    ///   - count: how many working sets.
    ///   - extraReps: added to every working set except a heavier last one, because the next weight is a big jump.
    func sets(of id: Exercise.ID, weightKg: Double, mode: SetMode, count: Int, extraReps: Int = 0, person: Person, steps: WeightSteps)
        -> [PlannedSet]
    {
        let working: [PlannedSet]
        if mode == .easier {
            working = easierReps.prefix(max(count, 1)).map {
                PlannedSet(kind: .working, role: .first, count: max($0 + extraReps, 1), weightKg: weightKg)
            }
        } else {
            let heavier = mode == .rising ? heavier(weightKg, steps) : nil, lighter = lighter(weightKg, steps)
            let reps = heavier == nil ? reps(of: id, for: person).hold : reps(of: id, for: person).rising
            let fewest = person.age >= older.fromAge ? older.lastSetReps : 1
            func set(_ role: SetRole, _ count: Int, _ weightKg: Double) -> PlannedSet {
                PlannedSet(kind: .working, role: role, count: max(count, fewest), weightKg: weightKg)
            }
            let middle = set(.middle, reps[1] + extraReps, weightKg)
            // At the same weight a much longer set would come close to the limit at once.
            let first = set(.first, (lighter == weightKg ? reps[1] + Self.moreRepsInFirstSetAtSameWeight : reps[0]) + extraReps, lighter)
            // More repetitions are for the usual weight only.
            let extraOfLast = heavier == nil ? extraReps : min(extraReps, 0)
            let last = set(.last, reps[Self.numberOfSetRoles - 1] + extraOfLast, heavier ?? weightKg)
            // Fewer are left when some were done with another exercise.
            working =
                switch count {
                case ...1: [middle]
                case Self.numberOfSetRoles - 1: [middle, last]
                default: [first, middle, last]
                }
        }
        return [warmUpSet(before: working[0].weightKg ?? weightKg, steps)] + working
    }

    /// The same target in every set, after an easy one.
    func sets(target: Int, isTimed: Bool, count: Int) -> [PlannedSet] {
        let grid = isTimed ? Self.secondsAreMultiplesOf : 1
        let easy = max(Int((Double(target) * warmUp.shareWithoutWeight / Double(grid)).rounded()), 1) * grid
        return [PlannedSet(kind: .warmUp, count: easy)] + Array(repeating: PlannedSet(kind: .working, count: target), count: max(count, 1))
    }

    private static let secondsAreMultiplesOf = 5
    private static let moreRepsInFirstSetAtSameWeight = 1

    private func warmUpSet(before weightKg: Double, _ steps: WeightSteps) -> PlannedSet {
        if steps.isHelp {
            let more = stepCount(at: weightKg, steps) * warmUp.stepsOfMoreHelp
            return PlannedSet(kind: .warmUp, count: warmUp.repsWithHelp, weightKg: steps.easier(weightKg, by: more))
        }
        let light = max(steps.roundedDown(weightKg * warmUp.share), steps.lowestToLift)
        // Nothing lighter to lift: the same movement without a weight.
        return PlannedSet(kind: .warmUp, count: warmUp.reps, weightKg: light < weightKg ? light : 0)
    }
}
