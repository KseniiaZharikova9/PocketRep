import Foundation
@testable import PocketRep

/// The numbers a person compares before and after a change of the rules.
struct YearsReport: Encodable {
    /// Without any change of weight or repetitions for so long, an exercise stands still.
    static let daysOfStandstill = 56
    private static let fewestResultsToJudge = 20
    private static let repsThatCountAsMissed = 2
    private static let percent = 100.0

    struct ExerciseReport: Encodable, Equatable {
        let exercise: Exercise.ID, load: String, workouts: Int
        let firstKg: Double?, lastKg: Double?, heaviestKg: Double?
        /// At the same weight and repetitions.
        let longestStandstillInDays: Int
        let percentOfWorkoutsInStandstill: Int
        let percentWithMissedMiddleSet: Int
        let percentWithMissedLastSet: Int
        let stepsDown: Int
        /// No new best for so long that the rules call it a stall. Breaks, returns and lighter starts begin anew.
        let percentOfWorkoutsInStall: Int
        let longestTimeWithoutNewBestInDays: Int
        let withoutHelp: WithoutHelp?
    }

    /// Assisted exercises that no longer need any help. The app has no harder version of them.
    struct WithoutHelp: Encodable, Equatable {
        let sinceDay: Int, workoutsSince: Int
        let firstReps: Int, lastReps: Int, daysAtTheMostReps: Int
    }

    /// What the app asked, and what came of it.
    struct Questions: Encodable, Equatable {
        let screens: Int, levels: Int, lighterStarts: Int, swaps: Int, forVariety: Int
        let screensPerYear: Double
    }

    let person: String, answers: YearsOfTraining.Answers, seed: UInt64
    let questions: Questions
    let percentOfMaximumLifted: Int
    let workouts: Int, blocks: Int
    let problems: [String]
    let exercises: [ExerciseReport]
    let exercisesNeverChanged: [Exercise.ID]

    init(_ years: YearsOfTraining, seed: UInt64) {
        person = years.person.name
        answers = years.answers
        self.seed = seed
        questions = Self.questions(years)
        let shares = years.results.values.joined().filter { !$0.isEasy }.compactMap(\.shareOfMaximum)
        percentOfMaximumLifted = Int((shares.reduce(0, +) / Double(max(shares.count, 1)) * Self.percent).rounded())
        let limit = try? TrainingRules.test().progress?.stall.limit(for: years.person.profile.experience)
        workouts = years.history.count
        blocks = years.plan.block
        problems = years.problems.map { "\($0)" }
        exercises = years.results.sorted { $0.key < $1.key }.compactMap { id, results in
            years.catalog[id].flatMap { Self.report($0, results.filter { !$0.isEasy }, limit) }
        }
        let blocks = Dictionary(grouping: years.history, by: \.position.block).values.map { workouts in
            Set(workouts.flatMap(\.exercises).map(\.exerciseID))
        }
        exercisesNeverChanged = blocks.dropFirst().reduce(blocks.first ?? []) { $0.intersection($1) }.sorted()
    }

    private static func questions(_ years: YearsOfTraining) -> Questions {
        let offers = years.offers.flatMap(\.exercises)
        let lighter = offers.count { if case .lighterStart = $0.change { true } else { false } }
        let days = Double(years.results.values.compactMap(\.last?.day).max() ?? 0)
        return Questions(
            screens: years.offers.count, levels: years.offers.count { $0.exercises.isEmpty }, lighterStarts: lighter,
            swaps: offers.count - lighter, forVariety: offers.count { $0.reason == .variety },
            screensPerYear: (Double(years.offers.count) / max(days / daysPerYear, 1) * tenths).rounded() / tenths)
    }

    private static let daysPerYear = 365.0
    private static let tenths = 10.0
    /// Longer without the exercise, it begins anew.
    private static let daysOfPause = 28

    /// For every workout, how long there has been no new best.
    private static func withoutNewBest(_ results: [YearsOfTraining.Result]) -> [(workouts: Int, days: Int)] {
        var best = results.first, workouts = 0, before = results.first
        return results.map { result in
            guard let last = best, let previous = before else { return (0, 0) }
            let isAnew = result.reason == .lighterStart || result.day - previous.day >= daysOfPause
            let isBetter = result.liftedKg > last.liftedKg || (result.liftedKg == last.liftedKg && result.done > last.done)
            before = result
            workouts += 1
            if isAnew || isBetter { (best, workouts) = (result, 0) }
            return (workouts, result.day - (best?.day ?? result.day))
        }
    }

    private static func report(_ exercise: Exercise, _ results: [YearsOfTraining.Result], _ limit: ProgressRules.StallLimit?)
        -> ExerciseReport?
    {
        guard results.count >= fewestResultsToJudge, let first = results.first, let last = results.last else { return nil }
        func share(_ matches: (YearsOfTraining.Result) -> Bool) -> Int {
            Int((Double(results.count(where: matches)) / Double(results.count) * percent).rounded())
        }
        let standstills = standstills(results), waits = withoutNewBest(results)
        let stalls = waits.count { wait in
            limit.map { wait.workouts >= $0.workoutsWithoutNewBest && wait.days >= $0.daysWithoutNewBest } ?? false
        }
        return ExerciseReport(
            exercise: exercise.id, load: exercise.load.rawValue, workouts: results.count, firstKg: first.weightKg, lastKg: last.weightKg,
            heaviestKg: results.compactMap(\.weightKg).max(), longestStandstillInDays: standstills.max() ?? 0,
            percentOfWorkoutsInStandstill: Int(
                (Double(standstills.count { $0 >= daysOfStandstill }) / Double(results.count) * percent).rounded()),
            percentWithMissedMiddleSet: share { $0.planned - $0.done >= repsThatCountAsMissed },
            percentWithMissedLastSet: share { $0.missedInLast >= repsThatCountAsMissed },
            stepsDown: results.count { [.lowerWeight, .moreHelp].contains($0.reason) },
            percentOfWorkoutsInStall: Int((Double(stalls) / Double(results.count) * percent).rounded()),
            longestTimeWithoutNewBestInDays: waits.map(\.days).max() ?? 0,
            withoutHelp: exercise.load == .assistance ? withoutHelp(results) : nil)
    }

    /// For every workout, how many days weight and repetitions have been the same.
    private static func standstills(_ results: [YearsOfTraining.Result]) -> [Int] {
        var start = results.first
        return results.map { result in
            if result.weightKg != start?.weightKg || result.planned != start?.planned { start = result }
            return result.day - (start?.day ?? result.day)
        }
    }

    private static func withoutHelp(_ results: [YearsOfTraining.Result]) -> WithoutHelp? {
        guard let start = results.firstIndex(where: { $0.weightKg == 0 }) else { return nil }
        let since = results[start...], most = since.map(\.planned).max() ?? 0
        return WithoutHelp(
            sinceDay: results[start].day, workoutsSince: since.count, firstReps: results[start].planned,
            lastReps: since.last?.planned ?? 0,
            daysAtTheMostReps: standstills(since.filter { $0.planned == most }).max() ?? 0)
    }

    /// One line for each person, to read without a program.
    var summary: String {
        let standing = exercises.filter { $0.longestStandstillInDays >= Self.daysOfStandstill }.count
        let average = exercises.isEmpty ? 0 : exercises.map(\.percentOfWorkoutsInStandstill).reduce(0, +) / exercises.count
        let free = exercises.compactMap { item in item.withoutHelp.map { "\(item.exercise) since day \($0.sinceDay)" } }
        return """
            \(person) \(answers.rawValue) \(seed): \(workouts) workouts, \(blocks) blocks, \(problems.count) problems, \
            standstill in \(standing) of \(exercises.count) exercises and \(average)% of workouts, \
            \(questions.screensPerYear) questions a year, never changed \(exercisesNeverChanged.count), without help: \(free.isEmpty ? "none" : free.joined(separator: ", "))
            """
    }
}
