import Foundation

/// Everything about a workout, also what was planned and not done. IDs and numbers only, and it stays on the device.
struct WorkoutRecord: Codable, Hashable, Sendable {
    enum Outcome: String, Codable, Sendable { case done, skipped }

    struct SetRecord: Codable, Hashable, Sendable {
        let kind: SetKind
        /// Nil in workouts from before every set had its own weight.
        var role: SetRole?
        /// Nil in a workout that was opened by an earlier version.
        var plannedCount: Int?
        var plannedWeightKg: Double?
        /// Nil when the set was skipped.
        var count: Int?
        var weightKg: Double?
        let outcome: Outcome
        /// Nil when unknown, as in a workout that was logged later.
        var doneAt: Date?
        var isEdited: Bool?
        /// Only on the set that decides, when the user said so.
        var repsInReserveAnswer: RepsInReserveAnswer?

        private enum CodingKeys: String, CodingKey {
            case kind, role, plannedCount, plannedWeightKg, count, weightKg, outcome, doneAt, isEdited
            case repsInReserveAnswer = "spare"
        }
    }

    struct Item: Codable, Hashable, Sendable {
        let exerciseID: Exercise.ID
        var load: LoadType?
        let machine: Int
        /// The range of repetitions or seconds, and the repetitions to leave in reserve.
        var target: ClosedRange<Int>?
        var reserve: Int?
        /// What the user said after the first set.
        var firstSetAnswer: FirstSetAnswer?
        var sets: [SetRecord]
        /// What the small model expected before the workout, also when it was not used.
        var prediction: RecordedPrediction?

        private enum CodingKeys: String, CodingKey {
            case exerciseID, load, machine, target, reserve, sets, prediction
            case firstSetAnswer = "repsLeft"
        }
    }

    /// The day of the plan before anything was swapped, added or made easier. Nil when an earlier version opened the workout.
    var planned: [Exercise.ID]?
    var items: [Item]
    var loadReduction: LoadReduction?
    var bodyWeightKg: Double?
    /// Added by hand after the day itself.
    var isLoggedLater = false
    var editedAt: Date?
    /// A walk that was not answered counts as skipped. Nil when unknown, as in a workout that was logged later.
    var walks: [WalkState]?
    /// All pauses together. Nil when there was none.
    var pausedSeconds: TimeInterval?

    private enum CodingKeys: String, CodingKey {
        case planned, items, bodyWeightKg, isLoggedLater, editedAt, walks, pausedSeconds
        case loadReduction = "ease"
    }
}

extension WorkoutRecord {
    init(_ draft: WorkoutDraft, isLoggedLater: Bool) {
        let warmUp = draft.warmUp
        planned = draft.planned
        loadReduction = draft.loadReduction
        bodyWeightKg = draft.bodyWeightKg
        self.isLoggedLater = isLoggedLater
        pausedSeconds = draft.pausedSeconds
        walks =
            isLoggedLater
            ? nil
            : draft.walks?.map { state in
                var state = state
                state.outcome = state.outcome ?? .skipped
                return state
            }
        items = draft.entries.map { entry in
            let light = warmUp?.exerciseID == entry.exerciseID ? warmUp : nil
            let done = entry.working.filter(\.isDone), asked = (done.last { $0.role == .middle } ?? done.last)?.id
            return Item(
                exerciseID: entry.exerciseID, load: entry.load, machine: entry.machine ?? 1, target: entry.planned?.target,
                reserve: entry.planned?.repsInReserve, firstSetAnswer: entry.firstSetAnswer,
                sets: (light?.sets ?? []).map { SetRecord(kind: .warmUp, set: $0, doneAt: light?.doneAt) }
                    + entry.sets.map { SetRecord($0, repsInReserveAnswer: $0.id == asked ? entry.repsInReserveAnswer : nil) },
                prediction: entry.prediction)
        }
    }

    /// Exercises whose weight stayed because of the small model.

    /// The corrected values of the working sets that were done.
    mutating func correct(_ exercises: [ExerciseLog], at date: Date) {
        var logs = exercises[...]
        for item in items.indices {
            let done = items[item].sets.indices.filter { items[item].sets[$0].kind == .working && items[item].sets[$0].outcome == .done }
            guard !done.isEmpty, let log = logs.popFirst() else { continue }
            for (index, set) in zip(done, log.sets)
            where items[item].sets[index].count != set.count || items[item].sets[index].weightKg != set.weightKg {
                items[item].sets[index].count = set.count
                items[item].sets[index].weightKg = set.weightKg
                items[item].sets[index].isEdited = true
                editedAt = date
            }
        }
    }
}

private extension WorkoutRecord.SetRecord {
    init(_ set: WorkoutDraft.Row, repsInReserveAnswer: RepsInReserveAnswer?) {
        self.init(
            kind: set.kind ?? .working, role: set.role, plannedCount: set.plannedCount, plannedWeightKg: set.plannedWeightKg,
            count: set.isDone ? set.count : nil,
            weightKg: set.isDone ? set.weightKg : nil, outcome: set.isDone ? .done : .skipped, doneAt: set.doneAt,
            repsInReserveAnswer: repsInReserveAnswer)
    }

    /// The warm-up of a workout that an earlier version opened: done as shown, or skipped together.
    init(kind: SetKind, set: SetLog, doneAt: Date?) {
        self.init(
            kind: kind, plannedCount: set.count, plannedWeightKg: set.weightKg, count: doneAt == nil ? nil : set.count,
            weightKg: doneAt == nil ? nil : set.weightKg, outcome: doneAt == nil ? .skipped : .done, doneAt: doneAt)
    }
}
