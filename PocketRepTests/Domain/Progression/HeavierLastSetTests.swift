import Foundation
import Testing
@testable import PocketRep

struct HeavierLastSetTests {
    private struct Fixture: Decodable {
        struct Rule: Decodable { let cases: [Example] }
        let setThree: Rule
    }
    private struct Example: Decodable {
        struct Result: Decodable {
            let kg: Double, planned: Int, done: Int, left: Int?, lastHeavier: Bool, lastShort: Int, hard: Bool, easy: Bool?
        }
        let name: String, nextReferenceKg: Double, newestFirst: [Result], stepShareOfSet3: Double, repsOfSet3: Int, excluded: Bool,
            readyReps: Int, set3IsHeavier: Bool
    }

    private static let exampleCount = 22
    private static let id = "back-squat"
    private let rules: TrainingRules
    private var scheme: SetScheme { rules.scheme }

    init() throws { rules = try .test() }

    private func examples() throws -> [Example] {
        let file = ProjectFolder.fixtures.appending(path: "set-schemes.json")
        return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: file)).setThree.cases
    }

    private func log(
        _ id: Exercise.ID = Self.id, kg: Double, planned: Int, done: Int, repsInReserveAnswer: RepsInReserveAnswer? = nil,
        lastKg: Double? = nil, lastPlanned: Int? = nil, lastShort: Int = 0, effort: Effort? = nil
    ) -> WorkoutLog {
        let last = lastPlanned ?? planned
        let sets: [WorkoutRecord.SetRecord] = [
            .init(kind: .working, role: .first, plannedCount: planned, count: planned, weightKg: kg, outcome: .done),
            .init(
                kind: .working, role: .middle, plannedCount: planned, count: done, weightKg: kg, outcome: .done,
                repsInReserveAnswer: repsInReserveAnswer),
            .init(kind: .working, role: .last, plannedCount: last, count: last - lastShort, weightKg: lastKg ?? kg, outcome: .done),
        ]
        var log = WorkoutLog(
            position: WorkoutPosition(block: 1, week: 3, day: 1), startedAt: .now, finishedAt: .now,
            exercises: [ExerciseLog(exerciseID: id, sets: sets.map { SetLog(count: $0.count ?? 0, weightKg: $0.weightKg) })],
            record: WorkoutRecord(items: [.init(exerciseID: id, machine: 1, sets: sets)]))
        log.effort = effort
        return log
    }

    /// Every case that came with the rule.
    @Test func theCasesOfTheFile() throws {
        let examples = try examples()
        #expect(examples.count == Self.exampleCount)
        for example in examples {
            let results = example.newestFirst.compactMap { result in
                ExerciseResult(
                    of: Self.id, machine: 1,
                    in: log(
                        kg: result.kg, planned: result.planned, done: result.done,
                        repsInReserveAnswer: result.left.flatMap(RepsInReserveAnswer.init),
                        lastKg: result.lastHeavier ? result.kg * (1 + example.stepShareOfSet3) : nil, lastShort: result.lastShort,
                        effort: result.hard ? .hard : result.easy == true ? .easy : nil))
            }
            #expect(results.count == example.newestFirst.count)
            #expect(scheme.repsNeeded(for: example.repsOfSet3, stepShare: example.stepShareOfSet3) == example.readyReps, "\(example.name)")
            let isTooBig = !scheme.isWithinLimit(example.stepShareOfSet3)
            let rule = HeavierLastSet(scheme: scheme, stepShare: example.stepShareOfSet3, reps: example.repsOfSet3, isHelp: false)
            #expect(
                (!example.excluded && !isTooBig && rule.isEarned(by: results, nextWeightKg: example.nextReferenceKg))
                    == example.set3IsHeavier, "\(example.name)")
        }
    }

    private func next(
        _ id: Exercise.ID = Self.id, _ profile: UserProfile = UserProfile(experience: .intermediate), isTooEarly: Bool = false,
        after history: [WorkoutLog]
    ) throws -> WeightSuggestion {
        let item = PlannedExercise(exerciseID: id, sets: scheme.workingSets, target: 8...12, restSeconds: 90, repsInReserve: 2)
        let progression = try NextWorkoutBuilder.test().progression
        return progression.weightSuggestion(
            for: .init(
                item: item, exercise: try #require(rules.catalog[id]), profile: profile, history: history, isTooEarlyToRise: isTooEarly))
    }

    private func last(_ suggestion: WeightSuggestion, _ id: Exercise.ID = Self.id, age: Int = 30, goal: Goal = .muscle) throws -> PlannedSet
    {
        let steps = WeightSteps(try #require(rules.catalog[id])), weight = try #require(suggestion.weightKg)
        return try #require(
            scheme.sets(
                of: id, weightKg: weight, mode: suggestion.mode, count: scheme.workingSets, extraReps: suggestion.extraReps,
                person: .init(age: age, goal: goal), steps: steps
            ).last)
    }

    /// Other exercises in between do not break the row. An exclusion always wins.
    @Test func withoutAnAnswerItTakesTwoWorkouts() throws {
        let good = log(kg: 50, planned: 10, done: 10), other = log("leg-press", kg: 100, planned: 10, done: 4)
        #expect(try next(after: [good]).mode == .hold)
        #expect(try next(after: [good, other, good]).mode == .rising)
        #expect(try next(after: [good, log(kg: 47.5, planned: 10, done: 10)]).mode == .hold)
        #expect(try next(isTooEarly: true, after: [good, good]).mode == .hold)
        let press = log("leg-press", kg: 100, planned: 10, done: 10)
        #expect(try next("leg-press", after: [press, press]).mode == .rising)
        #expect(try next("leg-press", UserProfile(experience: .intermediate, limitations: [.knee]), after: [press, press]).mode == .hold)
    }

    /// Repetitions are added to the first two sets only.
    @Test func aHeavierLastSetKeepsItsRepetitions() throws {
        let heavier = log(kg: 50, planned: 11, done: 11, lastKg: 55, lastPlanned: 6)
        let suggestion = try next(after: [heavier, heavier])
        #expect(suggestion.mode == .rising && suggestion.extraReps == 2)
        #expect(try last(suggestion).count == scheme.reps.compound.rising.last && last(suggestion).weightKg == 55)
        #expect(try last(suggestion, age: scheme.older.fromAge).count == scheme.older.lastSetReps)
        #expect(try last(suggestion, goal: .strength).count == scheme.reps.strengthGoalBarbell.rising.last)
        var same = suggestion
        same.mode = .hold
        #expect(try last(same).count == (scheme.reps.compound.hold.last ?? 0) + 2)
    }

    /// Fewer repetitions in the last set prove less, so nothing gets heavier sooner than when it asked for as many as the middle one.
    @Test func anEasierLastSetNeedsAnAnswerOrMoreWorkouts() throws {
        func easier(
            _ done: Int = 10, answer: RepsInReserveAnswer? = nil, lastShort: Int = 0, effort: Effort? = nil
        ) -> WorkoutLog {
            log(
                kg: 50, planned: done, done: done, repsInReserveAnswer: answer, lastPlanned: done - 2, lastShort: lastShort, effort: effort)
        }
        let silent = easier(), answered = easier(answer: .two)
        func row(_ workout: WorkoutLog, _ times: Int) -> [WorkoutLog] { Array(repeating: workout, count: times) }
        #expect(try next(after: row(silent, 3)).mode == .hold && next(after: row(silent, 4)).mode == .rising)
        #expect(try next(after: [answered]).mode == .rising && next(after: [easier(effort: .easy)]).mode == .rising)
        // One short was allowed when it was one of ten.
        #expect(try next(after: [easier(answer: .two, lastShort: 1)]).mode == .hold)
        // The next weight.
        let ready = easier(12)
        #expect(try next(after: row(ready, 3)).weightKg == 50 && next(after: row(ready, 4)).reason == .addWeight)
        #expect(try next(after: [answered, answered]).reason == .addWeight)
        // Ten done where eight were asked for are as good as before.
        let more = easier(lastShort: -2)
        #expect(try next(after: [more, more]).mode == .rising)
    }

    @Test func twoRepetitionsShortTakesTheWeightBackOnce() throws {
        let good = log(kg: 50, planned: 10, done: 10), short = log(kg: 50, planned: 10, done: 10, lastKg: 55, lastPlanned: 6, lastShort: 2)
        #expect(try next(after: [short, good, good]).mode == .hold)
        #expect(try next(after: [good, short, good, good]).mode == .hold)
        #expect(try next(after: [good, good, short, good, good]).mode == .rising)
        #expect(try next(after: [log(kg: 50, planned: 10, done: 10, repsInReserveAnswer: .two), short]).mode == .rising)
    }

    /// Less help is what makes it harder there.
    @Test func withHelpTheLastSetGetsLess() throws {
        let id = "assisted-pull-up", profile = UserProfile(weightKg: 100, experience: .intermediate),
            good = log(id, kg: 50, planned: 10, done: 10), before = log(id, kg: 50, planned: 10, done: 10, lastKg: 45, lastPlanned: 6)
        #expect(
            try next(id, profile, after: [good, good]).mode == .rising && next(id, profile, after: [good]).mode == .hold
                && next(id, profile, after: [before]).mode == .rising)
        // For a light person the same step is more than a fifth of what is lifted.
        #expect(try next(id, UserProfile(weightKg: 60, experience: .intermediate), after: [good, good]).mode == .hold)
    }

    /// 60 kg with 45 kg of help lift 15 kg, so 5 kg less help are a third more.
    @Test func helpIsCountedOnTheWeightReallyLifted() throws {
        let exercise = try #require(rules.catalog["assisted-pull-up"])
        func share(_ bodyWeightKg: Double?, _ help: Double, _ next: Double) -> Double? {
            WeightSteps(exercise, bodyWeightKg: bodyWeightKg).share(from: help, to: next)
        }
        #expect(share(60, 45, 40) == 1.0 / 3 && share(85, 10, 5) == 5.0 / 75)
        #expect(
            share(nil, 45, 40) == nil && share(40, 45, 40) == nil && !scheme.isWithinLimit(nil)
                && scheme.readyReps(usual: 10, stepShare: nil) == .max)
        // Raising the weight counts the same way: 100 kg with 50 kg of help need 13 repetitions, 60 kg with 45 kg of help need the most.
        func reason(_ bodyWeightKg: Double, _ help: Double, _ reps: Int) throws -> WeightSuggestion.Reason {
            let done = log(exercise.id, kg: help, planned: reps, done: reps)
            return try next(exercise.id, UserProfile(weightKg: bodyWeightKg, experience: .intermediate), after: [done, done]).reason
        }
        #expect(try reason(100, 50, 13) == .lessHelp && reason(100, 50, 12) == .addReps)
        #expect(try reason(60, 45, 14) == .addReps && reason(60, 45, 15) == .lessHelp)
    }

    /// The new weight comes first, the heavier set one workout later.
    @Test func aNewWeightStartsWithoutAHeavierSet() throws {
        let heavier = log(kg: 50, planned: 12, done: 12, lastKg: 55, lastPlanned: 6), raised = try next(after: [heavier, heavier])
        #expect(raised.reason == .addWeight && raised.mode == .hold)
        let first = log(kg: 52.5, planned: 10, done: 10),
            short = log(kg: 52.5, planned: 10, done: 10, lastKg: 57.5, lastPlanned: 6, lastShort: 2)
        #expect(try next(after: [first, heavier]).mode == .rising)
        // Tried at the new weight and too heavy: the usual rule again.
        #expect(
            try next(after: [first, short, first, heavier]).mode == .hold
                && next(after: [first, first, short, first, heavier]).mode == .rising)
        // Asked for in Adjust it is a new weight as well.
        let answered = log(kg: 50, planned: 10, done: 10, repsInReserveAnswer: .two),
            item = PlannedExercise(exerciseID: Self.id, sets: scheme.workingSets, target: 8...12, restSeconds: 90, repsInReserve: 2)
        let asked = try NextWorkoutBuilder.test().progression.weightSuggestion(
            for: .init(
                item: item, exercise: try #require(rules.catalog[Self.id]), profile: UserProfile(experience: .intermediate),
                history: [answered]), loadReduction: LoadReduction(reason: .heavier))
        #expect(asked.weightKg == 52.5 && asked.mode == .hold)
    }
}
