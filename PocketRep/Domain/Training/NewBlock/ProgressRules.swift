/// When the app offers something new at the start of a block, from ProgressRules.json. Plain rules, not a model.
struct ProgressRules: Decodable, Sendable {
    /// All of the numbers have to be reached.
    struct StallLimit: Decodable, Sendable {
        let workoutsWithoutNewBest: Int
        let daysWithoutNewBest: Int
    }

    struct Stall: Decodable, Sendable {
        struct Limits: Decodable, Sendable { let beginner: StallLimit, intermediate: StallLimit, advanced: StallLimit }

        let limits: Limits
        /// So many days without any workout start the count again.
        let breakDays: Int
        let lighterShare: Double
        let blocksAfterLighter: Int
        let blocksAfterSwap: Int
        /// After the first no, the second and so on. The last one stays.
        let blocksAfterDeclined: [Int]

        func limit(for experience: Experience) -> StallLimit {
            switch experience {
            case .beginner: limits.beginner
            case .intermediate: limits.intermediate
            case .advanced: limits.advanced
            }
        }
    }

    struct TopOfEquipment: Decodable, Sendable {
        let mostReps: Int
        let mostRepsOfSmallMuscles: Int
        /// With the most repetitions, before a harder exercise is offered.
        let workouts: Int
        let harderWithoutHelp: [Exercise.ID: [Exercise.ID]]
    }

    struct Variety: Decodable, Sendable {
        let blocksBetweenOffers: Int
        let blocksInPlan: Int
        let blocksNotUsed: Int
    }

    struct LevelLimit: Decodable, Sendable {
        let months: Int
        let workouts: Int
        var blocksDone: Int?
        var shareRaised: Double?
    }

    struct Level: Decodable, Sendable {
        let toIntermediate: LevelLimit
        let toAdvanced: LevelLimit
        let breakDays: Int
        /// As for a declined change.
        let blocksAfterNo: [Int]
    }

    /// Between two blocks that begin with a question, as long as no exercise stands still.
    let blocksBetweenQuestions: Int
    let mostChanges: Int
    let stall: Stall
    let topOfEquipment: TopOfEquipment
    let variety: Variety
    let level: Level
}

extension [Int] {
    /// The wait after so many refusals.
    func wait(afterDeclining times: Int) -> Int { isEmpty ? 0 : self[Swift.min(Swift.max(times, 1), count) - 1] }
}
