import Foundation

/// What was offered at the starts of blocks and what the user said, so nothing is asked too often.
struct BlockAnswers: Codable, Hashable, Sendable {
    enum Answer: String, Codable, Sendable { case lighter, swap, declined }

    /// Newest last. For each exercise only the last change and the last no.
    private(set) var exercises: [ExerciseAnswer] = []
    /// Weights to start again from, until a workout with them is done.
    var lighterStarts: [Exercise.ID: LighterStart] = [:]
    /// Until the level changes.
    private(set) var levelDeclined: LevelDeclined?
    /// The last block that began with a question of any kind.
    var lastAskedInStage: Int?
    /// Nil when the level is as old as the first workout.
    private(set) var levelSince: Date?

    struct ExerciseAnswer: Codable, Hashable, Sendable {
        let exercise: Exercise.ID
        let answer: Answer
        /// Of the block that began with it. Stages count finished blocks.
        let stage: Int
        /// How often the user said no since the last change.
        var timesDeclined = 0
    }

    struct LevelDeclined: Codable, Hashable, Sendable {
        let stage: Int
        let times: Int
    }

    struct LighterStart: Codable, Hashable, Sendable {
        let weightKg: Double
        let machine: Int
        let date: Date
    }

    mutating func note(_ answer: Answer, for exercise: Exercise.ID, stage: Int) {
        let isDeclined = answer == .declined
        let timesDeclined = isDeclined ? (last(for: exercise) { $0 == .declined }?.timesDeclined ?? 0) + 1 : 0
        exercises.removeAll { $0.exercise == exercise && (!isDeclined || $0.answer == .declined) }
        exercises.append(ExerciseAnswer(exercise: exercise, answer: answer, stage: stage, timesDeclined: timesDeclined))
    }

    mutating func declineLevel(stage: Int) { levelDeclined = LevelDeclined(stage: stage, times: (levelDeclined?.times ?? 0) + 1) }

    mutating func beginLevel(on date: Date) { (levelSince, levelDeclined) = (date, nil) }

    func last(for exercise: Exercise.ID, where matches: (Answer) -> Bool) -> ExerciseAnswer? {
        exercises.last { $0.exercise == exercise && matches($0.answer) }
    }
}
