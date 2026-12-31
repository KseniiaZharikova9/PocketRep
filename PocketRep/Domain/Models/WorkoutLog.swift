import Foundation

/// How the whole workout felt.
enum Effort: String, Codable, CaseIterable, Sendable { case easy, right, hard }

/// What was really done in one workout.
struct WorkoutLog: Codable, Hashable, Identifiable, Sendable {
    let position: WorkoutPosition
    let startedAt: Date
    let finishedAt: Date
    var exercises: [ExerciseLog]
    var effort: Effort?
    /// Made easier on purpose. Nil in logs from earlier versions.
    var wasEasy: Bool?
    /// Planned and real values of every set. Nil in logs from earlier versions.
    var record: WorkoutRecord?

    var id: Date { finishedAt }
}

extension WorkoutLog {
    private enum CodingKeys: String, CodingKey { case block, week, dayID, startedAt, finishedAt, exercises, effort, wasEasy, record }

    /// The first version with workouts saved no block and no week. Those workouts opened the first week.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        position = WorkoutPosition(
            block: try values.decodeIfPresent(Int.self, forKey: .block) ?? 1,
            week: try values.decodeIfPresent(Int.self, forKey: .week) ?? 1,
            day: try values.decode(Int.self, forKey: .dayID))
        startedAt = try values.decode(Date.self, forKey: .startedAt)
        finishedAt = try values.decode(Date.self, forKey: .finishedAt)
        exercises = try values.decode([ExerciseLog].self, forKey: .exercises)
        effort = try values.decodeIfPresent(Effort.self, forKey: .effort)
        wasEasy = try values.decodeIfPresent(Bool.self, forKey: .wasEasy)
        record = try values.decodeIfPresent(WorkoutRecord.self, forKey: .record)
    }

    func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(position.block, forKey: .block)
        try values.encode(position.week, forKey: .week)
        try values.encode(position.day, forKey: .dayID)
        try values.encode(startedAt, forKey: .startedAt)
        try values.encode(finishedAt, forKey: .finishedAt)
        try values.encode(exercises, forKey: .exercises)
        try values.encodeIfPresent(effort, forKey: .effort)
        try values.encodeIfPresent(wasEasy, forKey: .wasEasy)
        try values.encodeIfPresent(record, forKey: .record)
    }
}

extension WorkoutLog {
    /// Notes which sets the user corrected.
    func corrected(at date: Date) -> WorkoutLog {
        var log = self
        log.record?.correct(exercises, at: date)
        return log
    }
}
