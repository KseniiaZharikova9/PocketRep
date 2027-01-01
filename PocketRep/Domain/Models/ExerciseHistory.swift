import Foundation

/// The best set of one exercise in each workout, oldest first. Every machine has its own line,
/// because the numbers on two machines cannot be compared.
struct ExerciseHistory: Identifiable, Sendable {
    struct Result: Identifiable, Equatable, Sendable {
        let workout: WorkoutLog.ID
        let best: SetLog
        var id: Date { workout }
    }

    let exercise: Exercise
    /// The machine used last comes first.
    let machines: [Int]
    private let results: [Int: [Result]]

    var id: Exercise.ID { exercise.id }
    var isHelp: Bool { exercise.load == .assistance }
    var last: Result? { machines.first.flatMap { results[$0]?.last } }

    func results(machine: Int) -> [Result] { results[machine] ?? [] }

    /// The weight, or repetitions and seconds while the weight stays the same, since those go up first.
    func showsWeight(machine: Int) -> Bool { Set(results(machine: machine).map(\.best.weightKg)).count > 1 }

    /// The first of the best ones, so a tie shows when it was reached.
    func record(machine: Int) -> Result? {
        results(machine: machine).reduce(nil) { best, next in
            guard let best else { return next }
            return next.best.isBetter(than: best.best, isHelp: isHelp) ? next : best
        }
    }

    /// Nil when the exercise was never done.
    init?(_ exercise: Exercise, workouts: [WorkoutLog]) {
        let entries = workouts.sorted { $0.finishedAt > $1.finishedAt }.flatMap { workout in
            workout.exercises.filter { $0.exerciseID == exercise.id }.map { Entry(workout: workout.id, log: $0) }
        }
        self.init(exercise, newestFirst: entries)
    }

    private struct Entry {
        let workout: WorkoutLog.ID
        let log: ExerciseLog
    }

    private init?(_ exercise: Exercise, newestFirst entries: [Entry]) {
        var machines: [Int] = []
        var results: [Int: [Result]] = [:]
        for entry in entries {
            guard let best = entry.log.bestSet(isHelp: exercise.load == .assistance) else { continue }
            let machine = entry.log.machineNumber
            if !machines.contains(machine) { machines.append(machine) }
            results[machine, default: []].append(Result(workout: entry.workout, best: best))
        }
        guard !machines.isEmpty else { return nil }
        self.exercise = exercise
        self.machines = machines
        self.results = results.mapValues { $0.reversed() }
    }

    /// Every exercise with a result, the latest first.
    static func all(in workouts: [WorkoutLog], catalog: ExerciseCatalog) -> [ExerciseHistory] {
        var order: [Exercise.ID] = []
        var entries: [Exercise.ID: [Entry]] = [:]
        // One pass over the log, which grows for years.
        for workout in workouts.sorted(by: { $0.finishedAt > $1.finishedAt }) {
            for log in workout.exercises {
                if entries[log.exerciseID] == nil { order.append(log.exerciseID) }
                entries[log.exerciseID, default: []].append(Entry(workout: workout.id, log: log))
            }
        }
        return order.compactMap { id in catalog[id].flatMap { ExerciseHistory($0, newestFirst: entries[id] ?? []) } }
    }
}
