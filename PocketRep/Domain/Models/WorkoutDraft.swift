import Foundation

/// A workout in progress. Saved after every change, so it survives when the app is closed.
struct WorkoutDraft: Codable, Hashable, Sendable {
    /// One row of an exercise. The warm-up is number 0.
    struct Row: Codable, Hashable, Identifiable, Sendable {
        let id: Int
        /// Nil for a working set, also in drafts from earlier versions.
        var kind: SetKind?
        var role: SetRole?
        var count: Int
        var weightKg: Double?
        var isDone = false
        /// What the app suggested. Nil in drafts from earlier versions, like the date.
        var plannedCount: Int?
        var plannedWeightKg: Double?
        var doneAt: Date?

        var isWarmUp: Bool { kind == .warmUp }
    }

    struct Entry: Codable, Hashable, Sendable {
        let exerciseID: Exercise.ID
        var sets: [Row]
        /// Answered once, in the first workout of an exercise with a weight.
        var firstSetAnswer: FirstSetAnswer?
        /// Kept here because the plan can change while the workout is open. Nil in drafts from earlier versions.
        var planned: PlannedExercise?
        /// Which of the user's machines. Nil in drafts from earlier versions.
        var machine: Int?
        var load: LoadType?
        /// After the middle set, or after the last one where there is no middle. Nil when not answered.
        var repsInReserveAnswer: RepsInReserveAnswer?
        var prediction: RecordedPrediction?
        /// The sets that count.
        var working: [Row] { sets.filter { !$0.isWarmUp } }
        /// A warm-up that was left out does not keep an exercise open.
        var isDone: Bool { working.allSatisfy(\.isDone) }

        private enum CodingKeys: String, CodingKey {
            case exerciseID, sets, planned, machine, load, prediction
            case firstSetAnswer = "repsLeft"
            case repsInReserveAnswer = "spare"
        }
    }

    let position: WorkoutPosition
    let startedAt: Date
    var entries: [Entry]
    var index = 0
    /// A moment, not a countdown, so it stays right while the app is in the background.
    var restEndsAt: Date?
    var loadReduction: LoadReduction?
    /// The lesson of this workout.
    var tip: Tip?
    /// Nil until the warm-up is done or skipped.
    var isWarmedUp: Bool?
    /// The light sets that were offered. Nil until the warm-up is done or skipped.
    var warmUp: WarmUp?
    /// The day of the plan when the workout started, before it was made easier.
    var planned: [Exercise.ID]?
    var bodyWeightKg: Double?
    /// Nil in drafts from earlier versions, which had no walk.
    var walks: [WalkState]?
    /// Nil while the workout runs.
    var pausedAt: Date?
    /// All finished pauses together. Nil when there was none.
    var pausedSeconds: TimeInterval?

    struct WarmUp: Codable, Hashable, Sendable {
        let exerciseID: Exercise.ID
        let sets: [SetLog]
        /// Nil when skipped.
        let doneAt: Date?
    }

    private enum CodingKeys: String, CodingKey {
        case startedAt, entries, index, restEndsAt, tip, isWarmedUp, warmUp, planned, bodyWeightKg, walks, pausedAt, pausedSeconds
        case position = "slot"
        case loadReduction = "ease"
    }
}

extension WorkoutDraft.Row {
    init(id: Int, _ set: PlannedSet) {
        self.init(
            id: id, kind: set.kind == .warmUp ? .warmUp : nil, role: set.role, count: set.count, weightKg: set.weightKg,
            plannedCount: set.count, plannedWeightKg: set.weightKg)
    }

    /// A new suggestion of the app, not a change by the user.
    mutating func suggest(_ set: PlannedSet) {
        (count, weightKg, plannedCount, plannedWeightKg) = (set.count, set.weightKg, set.count, set.weightKg)
    }
}

extension WorkoutDraft.Entry {
    init(planned: PlannedExercise, target: WeightSuggestion, machine: Int, load: LoadType) {
        self.init(exerciseID: planned.exerciseID, sets: Self.rows(target.sets), planned: planned, machine: machine, load: load)
    }

    /// The warm-up is not numbered.
    static func rows(_ sets: [PlannedSet]) -> [WorkoutDraft.Row] {
        let hasWarmUp = sets.first?.kind == .warmUp
        return sets.enumerated().map { WorkoutDraft.Row(id: hasWarmUp ? $0.offset : $0.offset + 1, $0.element) }
    }
}

extension WorkoutDraft {
    /// The sets that count.
    var allSets: [Row] { entries.flatMap(\.working) }
    var hasProgress: Bool { allSets.contains(where: \.isDone) }
    /// Also when only a warm-up set was done.
    var isBegun: Bool { entries.contains { $0.sets.contains(where: \.isDone) } }
    /// The workout as it was planned when it started, whatever the plan says now.
    func day(in schedule: WeekSchedule) -> TrainingDay {
        TrainingDay(
            id: position.day,
            focus: loadReduction?.isFullBody == true ? .fullBody : schedule.days.first { $0.id == position.day }?.focus ?? .fullBody,
            exercises: entries.compactMap(\.planned),
            walks: walks.map { states in
                Walks(before: states.first { $0.place == .before }?.walk, after: states.first { $0.place == .after }?.walk)
            })
    }

    mutating func markAllDone() {
        for entry in entries.indices {
            for set in entries[entry].sets.indices { entries[entry].sets[set].isDone = true }
        }
    }

    /// The walk to do now: one before the first set, and one when all sets are done.
    var openWalk: WalkState? {
        let place: Walks.Place = openSetCount == 0 ? .after : .before
        guard place == .after || !isBegun else { return nil }
        return walks?.first { $0.place == place && $0.outcome == nil }
    }

    mutating func changeOpenWalk(_ change: (inout WalkState) -> Void) {
        guard let place = openWalk?.place, var states = walks, let index = states.firstIndex(where: { $0.place == place }) else { return }
        change(&states[index])
        walks = states
    }

    var openSetCount: Int { allSets.count { !$0.isDone } }

    /// Only the sets that were done.
    func log(finishedAt: Date, isLoggedLater: Bool = false) -> WorkoutLog {
        let exercises = entries.compactMap { entry -> ExerciseLog? in
            let sets = entry.working.filter(\.isDone).map { SetLog(count: $0.count, weightKg: $0.weightKg) }
            return sets.isEmpty
                ? nil : ExerciseLog(exerciseID: entry.exerciseID, sets: sets, machine: entry.machine == 1 ? nil : entry.machine)
        }
        return WorkoutLog(
            position: position, startedAt: startedAt, finishedAt: finishedAt, exercises: exercises, effort: nil,
            wasEasy: loadReduction?.isEasy ?? false,
            record: WorkoutRecord(self, isLoggedLater: isLoggedLater))
    }
}
