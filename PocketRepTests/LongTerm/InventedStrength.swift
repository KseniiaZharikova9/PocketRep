import Foundation
@testable import PocketRep

/// What the invented person can really lift. The app never sees it, only the sets that were done.
/// A simple model: strength grows fast at first and then levels off, tiredness grows with every set, and no two days are the same.
struct InventedStrength {
    private enum Model {
        /// Epley: the one repetition maximum is the weight times 1 + repetitions / 30.
        static let repsThatDoubleTheEstimatedMaximum = 30.0
        /// The strength for ten repetitions of the first weight, and how much more a person has.
        static let maximumForTenReps = 1.33
        static let leastReserve = 1.0
        static let usualReserve = 1.115
        static let spreadOfReserve = 0.09
        static let spreadOfOneDay = 0.03
        static let leftAfterEachSet = 0.975
        static let firstRepsWithoutWeight = 14.0
        static let firstHoldInSeconds = 45.0
        static let lightestLiftInKg = 4.0
        /// Lifting the own body cannot double.
        static let shareOfGrowthWithHelp = 0.6
        static let lossPerDayOfBreak = 0.004
        static let daysWithoutLoss = 14
        static let leastLeftAfterBreak = 0.7
        /// A new exercise is easier for a muscle that is already trained.
        static let shareOfGainsForNewExercises = 0.5
        static let regainedPerWorkout = 0.012
    }

    let person: InventedPerson
    private var firstMaximum: [Exercise.ID: Double] = [:]
    private var workouts: [Exercise.ID: Double] = [:]
    private var workoutsOfMuscle: [MainMuscle: Double] = [:]
    private var shareLeftAfterBreak = 1.0

    init(_ person: InventedPerson) { self.person = person }

    mutating func rested(days: Int) {
        let lost = Double(max(days - Model.daysWithoutLoss, 0)) * Model.lossPerDayOfBreak
        shareLeftAfterBreak =
            lost > 0
            ? max(shareLeftAfterBreak * (1 - lost), Model.leastLeftAfterBreak) : min(shareLeftAfterBreak + Model.regainedPerWorkout, 1)
    }

    mutating func trained(_ exercise: Exercise) {
        workouts[exercise.id, default: 0] += 1
        workoutsOfMuscle[exercise.mainMuscle] = max(workoutsOfMuscle[exercise.mainMuscle] ?? 0, workouts[exercise.id] ?? 0)
    }

    /// - Parameter firstWeightKg: what the app suggests somebody new to the exercise.
    mutating func today(_ exercise: Exercise, firstWeightKg: Double?, random: inout RepeatableRandom) -> Today {
        let first = firstMaximum[exercise.id] ?? newMaximum(exercise, firstWeightKg, &random)
        if firstMaximum[exercise.id] == nil {
            workouts[exercise.id] = (workoutsOfMuscle[exercise.mainMuscle] ?? 0) * Model.shareOfGainsForNewExercises
        }
        firstMaximum[exercise.id] = first
        let growth = (person.finalStrengthShare - 1) * (exercise.load == .assistance ? Model.shareOfGrowthWithHelp : 1)
        let reached = 1 - exp(-workouts[exercise.id, default: 0] / person.workoutsToMostOfIt)
        let maximum = first * (1 + growth * reached) * shareLeftAfterBreak
        return Today(
            maximum: maximum, form: maximum * (1 + Model.spreadOfOneDay * random.normal()), exercise: exercise,
            bodyWeightKg: person.profile.weightKg)
    }

    private func newMaximum(_ exercise: Exercise, _ firstWeightKg: Double?, _ random: inout RepeatableRandom) -> Double {
        let reserve = max(Model.usualReserve + Model.spreadOfReserve * random.normal(), Model.leastReserve)
        guard exercise.usesWeight else {
            return (exercise.isTimed ? Model.firstHoldInSeconds : Model.firstRepsWithoutWeight) * reserve
        }
        let weight = firstWeightKg ?? 0
        let lifted = exercise.load == .assistance ? person.profile.weightKg - weight : weight
        return max(lifted, Model.lightestLiftInKg) * Model.maximumForTenReps * reserve
    }

    /// One exercise on one day. Every set leaves less.
    struct Today {
        /// Without the good or bad day.
        let maximum: Double
        fileprivate(set) var form: Double
        let exercise: Exercise
        let bodyWeightKg: Double

        func possibleCount(weightKg: Double?) -> Int {
            guard exercise.usesWeight, let weightKg else { return max(Int(form), 1) }
            let lifted = max(InventedStrength.liftedKg(exercise, weightKg, bodyWeightKg: bodyWeightKg), 1)
            return max(Int(Model.repsThatDoubleTheEstimatedMaximum * (form / lifted - 1)), 0)
        }

        mutating func didSet() { form *= Model.leftAfterEachSet }
    }

    static func maximum(liftedKg: Double, reps: Int) -> Double {
        liftedKg * (1 + Double(reps) / Model.repsThatDoubleTheEstimatedMaximum)
    }

    static func liftedKg(_ exercise: Exercise, _ weightKg: Double, bodyWeightKg: Double) -> Double {
        exercise.load == .assistance ? bodyWeightKg - weightKg : weightKg
    }
}
