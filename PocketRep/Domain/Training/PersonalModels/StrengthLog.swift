import Foundation

/// The training log in the form the model reads.
struct StrengthLog: Sendable {
    let catalog: ExerciseCatalog
    var calendar = Calendar.current

    static func series(_ id: Exercise.ID, machine: Int) -> String { "\(id)#\(machine)" }

    /// The weight that is moved. Nil when it is not known, or when there is none.
    func load(_ weightKg: Double?, of exercise: Exercise, bodyWeightKg: Double?) -> Double? {
        guard !exercise.isTimed, let weightKg else { return nil }
        let load: Double? =
            switch exercise.load {
            case .bodyweight: nil
            case .assistance: bodyWeightKg.map { $0 - weightKg }
            case .dumbbells, .singleDumbbell, .barbell, .smith, .plates, .stack, .cable: weightKg
            }
        return load.flatMap { $0 > 0 ? $0 : nil }
    }

    /// One record for each exercise, machine and day: the middle set, or the last one where all were the same. Workouts from before the full log have none.
    func records(_ history: [WorkoutLog]) -> [StrengthRecord] {
        struct Key: Hashable { let series: String, day: Date }
        var latest: [Key: StrengthRecord] = [:]
        for workout in history {
            guard let record = workout.record else { continue }
            for item in record.items {
                guard let exercise = catalog[item.exerciseID],
                    let set = item.hasRoles ? item.done(.middle) : item.sets.last(where: { $0.kind == .working && $0.outcome == .done }),
                    let reps = set.count,
                    let load = load(set.weightKg, of: exercise, bodyWeightKg: record.bodyWeightKg)
                else { continue }
                let series = Self.series(item.exerciseID, machine: item.machine), date = set.doneAt ?? workout.finishedAt
                let key = Key(series: series, day: calendar.startOfDay(for: date))
                if let other = latest[key], other.date > date { continue }
                let planned = set.plannedCount ?? item.target?.lowerBound ?? reps
                // Fewer reps alone can also mean that the set was cut short.
                let isFailed = reps < planned && set.repsInReserveAnswer == .zero
                latest[key] = StrengthRecord(
                    series: series, date: date, loadKg: load, reps: reps, plannedReps: planned,
                    repsInReserve: set.repsInReserveAnswer.flatMap { $0 == .many ? nil : $0.rawValue }, isFailed: isFailed,
                    isEasyWeek: workout.wasEasy ?? false)
            }
        }
        return latest.values.sorted { ($0.date, $0.series) < ($1.date, $1.series) }
    }
}
