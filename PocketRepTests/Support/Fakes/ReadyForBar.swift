@testable import PocketRep

/// Says for every bar whether the person can start with it, whatever the table says.
struct ReadyForBar: StartingWeightAdvising {
    let base: StartingWeightAdvisor
    let isReady: Bool

    func canStart(_ exercise: Exercise, profile: UserProfile) -> Bool { exercise.load != .barbell || isReady }

    func firstWeight(for exercise: Exercise, profile: UserProfile, stepKg: Double?) -> Double? {
        base.firstWeight(for: exercise, profile: profile, stepKg: stepKg)
    }
    var workoutsBeforeBarbell: Int { base.workoutsBeforeBarbell }
    func isReadyForBar(lifted: [Double], bar: LoadType) -> Bool { base.isReadyForBar(lifted: lifted, bar: bar) }
    func adjust(_ set: SetLog, answer: FirstSetAnswer, steps: WeightSteps) -> SetLog { base.adjust(set, answer: answer, steps: steps) }
}
