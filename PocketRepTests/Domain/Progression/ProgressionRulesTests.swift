import Foundation
import SwiftData
import Testing
@testable import PocketRep

/// How the middle set moves the weights of all sets.
struct ProgressionRulesTests {
    private let rules: ProgressionRules
    private let catalog: ExerciseCatalog

    init() throws {
        rules = try NextWorkoutBuilder.test().progression
        catalog = try .test()
    }

    /// One workout with all three working sets.
    private struct Sets {
        var kg = 50.0
        var lastKg: Double?
        var done = [12, 10, 10]
        var planned = [12, 10, 10]
        var repsInReserveAnswer: RepsInReserveAnswer?
        var effort: Effort?
        var week = 3
    }

    private func log(_ id: Exercise.ID, _ sets: Sets) -> WorkoutLog {
        let roles: [SetRole] = [.first, .middle, .last], weights = [sets.kg, sets.kg, sets.lastKg ?? sets.kg]
        let rows = roles.indices.map { place in
            WorkoutRecord.SetRecord(
                kind: .working, role: roles[place], plannedCount: sets.planned[place], count: sets.done[place], weightKg: weights[place],
                outcome: .done,
                repsInReserveAnswer: roles[place] == .middle ? sets.repsInReserveAnswer : nil)
        }
        return WorkoutLog(
            position: WorkoutPosition(block: 1, week: sets.week, day: 1), startedAt: .now, finishedAt: .now,
            exercises: [ExerciseLog(exerciseID: id, sets: zip(sets.done, weights).map { SetLog(count: $0, weightKg: $1) })],
            effort: sets.effort, wasEasy: sets.week == PlanConstants.weeksInTrainingBlock,
            record: WorkoutRecord(items: [.init(exerciseID: id, machine: 1, sets: rows)]))
    }

    /// As a version before every set had its own weight saved it.
    private func oldLog(_ id: Exercise.ID, _ sets: [(Int, Double?)]) -> WorkoutLog {
        WorkoutLog(
            position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: .now, finishedAt: .now,
            exercises: [ExerciseLog(exerciseID: id, sets: sets.map { SetLog(count: $0.0, weightKg: $0.1) })])
    }

    private func suggest(
        _ id: Exercise.ID = "back-squat", _ profile: UserProfile = UserProfile(experience: .intermediate), isTooEarly: Bool = false,
        loadReduction: LoadReduction? = nil, after history: [WorkoutLog]
    ) throws -> WeightSuggestion {
        let item = PlannedExercise(exerciseID: id, sets: rules.scheme.workingSets, target: 8...12, restSeconds: 90, repsInReserve: 2)
        return rules.weightSuggestion(
            for: .init(item: item, exercise: try #require(catalog[id]), profile: profile, history: history, isTooEarlyToRise: isTooEarly),
            loadReduction: loadReduction)
    }

    private func suggest(_ id: Exercise.ID = "back-squat", after workouts: [Sets]) throws -> WeightSuggestion {
        try suggest(id, after: workouts.map { log(id, $0) })
    }

    /// Does what the app asks, over and over.
    private func weights(
        _ id: Exercise.ID, from kg: Double, workouts: Int, answer: RepsInReserveAnswer?, experience: Experience = .intermediate
    ) throws -> [(kg: Double, count: Int)] {
        let usual = rules.scheme.usualReps(of: id, for: .init(age: 30, goal: .muscle))
        var history = [log(id, Sets(kg: kg, done: [usual, usual, usual], planned: [usual, usual, usual], repsInReserveAnswer: answer))],
            made: [(kg: Double, count: Int)] = []
        for _ in 0..<workouts {
            let next = try suggest(id, UserProfile(experience: experience), after: history), weight = try #require(next.weightKg)
            made.append((weight, next.count))
            history.insert(
                log(
                    id,
                    Sets(
                        kg: weight, done: [next.count, next.count, next.count], planned: [next.count, next.count, next.count],
                        repsInReserveAnswer: answer)), at: 0)
        }
        return made
    }

    /// Repetitions alone have to reach the number, so it takes longer, but it goes up.
    @Test func whoeverNeverAnswersStillMovesUp() throws {
        let silent = try weights("back-squat", from: 50, workouts: 5, answer: nil)
        #expect(silent.map(\.count) == [11, 12, 12, 10, 11] && silent.map(\.kg) == [50, 50, 50, 52.5, 52.5])
        let answering = try weights("back-squat", from: 50, workouts: 2, answer: .two)
        #expect(answering.map(\.kg) == [50, 52.5])
        // From 5 to 6 kg is a big step. After two workouts at the most repetitions it comes anyway.
        for id in ["goblet-squat", "dumbbell-lateral-raise"] {
            let most = rules.scheme.mostReps(of: id), long = try weights(id, from: 5, workouts: 30, answer: nil)
            let first = try #require(long.firstIndex { $0.kg == 6 })
            #expect(long[first - 1].count == most && long[first - 2].count == most && long[first - 3].count == most - 1, "\(id)")
            #expect(try #require(long.last).kg > 6 && long.allSatisfy { $0.count <= most })
        }
        for answer in [RepsInReserveAnswer.zero, .one] {
            #expect(try weights("back-squat", from: 50, workouts: 6, answer: answer).allSatisfy { $0.kg == 50 && $0.count == 10 })
        }
    }

    /// Nothing on the machine yet: no share can be worked out, so the most repetitions decide.
    @Test func anEmptyMachineGetsItsFirstPlates() throws {
        let most = rules.scheme.mostReps(of: "leg-press"), long = try weights("leg-press", from: 0, workouts: 12, answer: .two)
        let first = try #require(long.firstIndex { $0.kg > 0 })
        #expect(long[..<first].suffix(2).allSatisfy { $0.count == most })
    }

    /// 10 to 12 kg is 20%: 17 repetitions, done and left together, twice in a row.
    @Test func theSizeOfTheStepDecidesHowManyRepetitionsAreNeeded() throws {
        func twice(_ kg: Double, _ done: Int, _ answer: RepsInReserveAnswer) throws -> WeightSuggestion.Reason {
            try suggest(
                "goblet-squat",
                after: Array(
                    repeating: Sets(kg: kg, done: [done, done, done], planned: [done, done, done], repsInReserveAnswer: answer), count: 2)
            ).reason
        }
        #expect(
            try twice(10, 14, .two) == .addReps && twice(10, 14, .three) == .addWeight && twice(10, 13, .many) == .addWeight
                && twice(10, 12, .many) == .addReps)
        #expect(try twice(20, 10, .two) == .addReps && twice(20, 10, .three) == .addWeight)
        // Other exercises in between do not break the row, one workout that went badly does.
        let good = log("back-squat", Sets(repsInReserveAnswer: .two)), other = log("leg-press", Sets(done: [12, 5, 5])),
            bad = log("back-squat", Sets(done: [12, 9, 10]))
        #expect(try suggest(after: [good, other, good]).reason == .addWeight && suggest(after: [good, bad, good]).reason == .onceMore)
    }

    @Test func twoGoodWorkoutsWithRepsToSpareRaiseTheWeight() throws {
        let good = Sets(repsInReserveAnswer: RepsInReserveAnswer(rawValue: 2)), noAnswer = Sets()
        #expect(try suggest(after: [WorkoutLog]()).reason == .firstTime)
        #expect(try suggest(after: [good]).reason == .onceMore && suggest(after: [good]).weightKg == 50)
        let up = try suggest(after: [good, good])
        #expect(up.weightKg == 52.5 && up.reason == .addWeight && up.count == 10 && up.mode == .hold)
        // Without an answer nobody knows whether there was something left.
        #expect(try suggest(after: [noAnswer, noAnswer]).reason == .addReps && suggest(after: [noAnswer]).count == 11)
        #expect(try suggest(after: [Sets(done: [12, 12, 12]), Sets(done: [12, 12, 12])]).reason == .addWeight)
        #expect(try suggest(after: [Sets(effort: .easy), Sets(effort: .easy)]).reason == .addWeight)
        // The good workouts have to be at the same weight.
        #expect(try suggest(after: [good, Sets(kg: 47.5, repsInReserveAnswer: RepsInReserveAnswer(rawValue: 2))]).reason == .onceMore)
    }

    @Test func theLastSetRisesAfterOneGoodAnswerAndWaitsAfterAMiss() throws {
        let good = Sets(repsInReserveAnswer: RepsInReserveAnswer(rawValue: 2))
        let missed = Sets(lastKg: 55, done: [12, 10, 3], planned: [12, 10, 6])
        #expect(try suggest(after: [Sets()]).mode == .hold)
        #expect(try suggest(after: [good]).mode == .rising)
        #expect(try suggest(after: [missed, good]).mode == .hold && suggest(after: [missed, good]).reason == .tryAgain)
        #expect(try suggest(after: [missed, missed, good]).mode == .hold && suggest(after: [missed, missed, good]).weightKg == 50)
        // A beginner's first weeks and a protected area.
        #expect(try suggest("back-squat", isTooEarly: true, after: [log("back-squat", good)]).mode == .hold)
        #expect(
            try suggest("leg-press", UserProfile(experience: .intermediate, limitations: [.knee]), after: [log("leg-press", good)]).mode
                == .hold)
    }

    @Test func missingTheMiddleSetTwiceLowersTheWeight() throws {
        let miss = Sets(done: [12, 7, 7])
        #expect(try suggest(after: [miss]).reason == .tryAgain && suggest(after: [miss]).weightKg == 50)
        let lower = try suggest(after: [miss, miss])
        #expect(lower.weightKg == 47.5 && lower.reason == .lowerWeight)
        // One repetition short is no miss.
        #expect(try suggest(after: [Sets(done: [12, 9, 9]), miss]).reason == .tryAgain)
        #expect(
            try suggest(
                "leg-extension",
                after: [Sets(kg: 5, done: [8, 8, 8], planned: [15, 12, 12]), Sets(kg: 5, done: [8, 8, 8], planned: [15, 12, 12])]
            ).weightKg == 5)
    }

    @Test func aStepThatIsTooBigNeedsMoreRepsFirst() throws {
        // From 10 kg the dumbbells come in steps of two.
        let ten = try suggest("goblet-squat", after: [Sets(kg: 10)])
        #expect(ten.weightKg == 10 && ten.count == 11 && ten.extraReps == 1 && ten.reason == .addReps)
        let atTheTop = Sets(kg: 10, done: [17, 15, 15], planned: [17, 15, 15])
        #expect(try suggest("goblet-squat", after: [atTheTop]).weightKg == 10)
        let top = try suggest("goblet-squat", after: [atTheTop, atTheTop])
        #expect(top.weightKg == 12 && top.count == 10 && top.extraReps == 0 && top.reason == .addWeight)
        #expect(
            try suggest("goblet-squat", after: [Sets(kg: 10, repsInReserveAnswer: RepsInReserveAnswer(rawValue: 0))]).reason == .onceMore)
        // An odd weight that was recorded stays, and the next change is a real one.
        let odd = Sets(kg: 13, repsInReserveAnswer: RepsInReserveAnswer(rawValue: 2))
        #expect(try suggest("goblet-squat", after: [odd]).weightKg == 13 && suggest("goblet-squat", after: [odd, odd]).weightKg == 14)
    }

    @Test func hardWorkoutsAndLighterWeeksDoNotRaise() throws {
        let good = Sets(repsInReserveAnswer: RepsInReserveAnswer(rawValue: 2)), hard = Sets(effort: .hard)
        #expect(try suggest(after: [hard, good, good]).reason == .feltHard)
        let loadReduction = LoadReduction(reason: .lighterWeek, isEasierWorkout: true)
        let easier = try suggest(loadReduction: loadReduction, after: [log("back-squat", good), log("back-squat", good)])
        #expect(easier.reason == .lighterWeek && easier.weightKg == 45 && easier.mode == .easier)
        // After the lighter week the last building week counts.
        #expect(try suggest(after: [Sets(kg: 45, week: PlanConstants.weeksInTrainingBlock), good, good]).weightKg == 52.5)
    }

    @Test func aBreakAndAnEasierWorkoutAreNotStacked() throws {
        let last = log("back-squat", Sets(kg: 100))
        // One step lighter is 90. The break alone asks for 70.
        #expect(
            try suggest(loadReduction: LoadReduction(reason: .eightWeeksOff, loadShare: 0.7, isEasierWorkout: true), after: [last]).weightKg
                == 70)
        #expect(
            try suggest(loadReduction: LoadReduction(reason: .twoWeeksOff, loadShare: 0.95, isEasierWorkout: true), after: [last]).weightKg
                == 90)
    }

    @Test func oldWorkoutsCountWithTheirLastWeight() throws {
        let old = oldLog("back-squat", [(12, 47.5), (12, 50)])
        #expect(try suggest(after: [old]).weightKg == 50)
        #expect(try suggest(after: [old, old]).weightKg == 52.5)
        #expect(try suggest("lat-pulldown", after: [oldLog("lat-pulldown", [(8, nil), (8, nil)])]).reason == .firstTime)
    }

    @Test func bodyweightWorkHasNoWeightAndStopsAtALimit() throws {
        let next = try suggest("push-up", after: [oldLog("push-up", [(12, nil), (12, nil)])])
        #expect(next.count == 13 && next.weightKg == nil && next.reason == .addReps)
        #expect(try suggest("push-up", after: [oldLog("push-up", [(30, nil), (30, nil)])]).reason == .atTheTop)
    }

    @Test func summaryReportsOnlyRealImprovements() throws {
        let catalog = try ExerciseCatalog.test()
        let before = oldLog("back-squat", [(8, 50), (8, 50)])
        let better = WorkoutSummary(workout: oldLog("back-squat", [(9, 50)]), earlierWorkouts: [before], catalog: catalog)
        #expect(better.improvements.map(\.after.count) == [9] && better.setCount == 1)
        #expect(WorkoutSummary(workout: before, earlierWorkouts: [before], catalog: catalog).improvements.isEmpty)
        #expect(!WorkoutSummary(workout: before, earlierWorkouts: [], catalog: catalog).hasComparison)
    }

    /// 30 kg for 10 repetitions is a little more than 32.5 kg for 6, and less than 32.5 kg for 8.
    @Test(arguments: [(6, false), (8, true)])
    func aBlockIsBetterOnlyWithWeightAndRepetitionsTogether(reps: Int, isBetter: Bool) throws {
        let results = try blockResults("back-squat", [(10, 30)], then: [(reps, 32.5)])
        #expect(results.improvements.map(\.after) == (isBetter ? [SetLog(count: reps, weightKg: 32.5)] : []))
    }

    /// The strongest set of a workout is not always its heaviest.
    @Test func aBlockStartsFromTheStrongestSetOfItsFirstWorkout() throws {
        let results = try blockResults("back-squat", [(10, 30), (6, 32.5)], then: [(11, 30), (6, 32.5)])
        #expect(results.improvements.map(\.before) == [SetLog(count: 10, weightKg: 30)])
        #expect(results.improvements.map(\.after) == [SetLog(count: 11, weightKg: 30)])
    }

    /// With help the lifted weight is the body without the help, and less help for far fewer repetitions is not better.
    @Test func helpCountsAgainstTheBodyWeight() throws {
        let id = try #require(catalog.exercises.first { $0.load == .assistance }).id
        #expect(try blockResults(id, [(10, 30)], then: [(5, 27.5)], bodyWeightKg: 70).improvements.isEmpty)
        #expect(try blockResults(id, [(10, 30)], then: [(9, 27.5)], bodyWeightKg: 70).improvements.count == 1)
        // Without a known body weight less help is better, as before.
        #expect(try blockResults(id, [(10, 30)], then: [(5, 27.5)]).improvements.count == 1)
    }

    private func blockResults(
        _ id: Exercise.ID, _ first: [(Int, Double?)], then last: [(Int, Double?)], bodyWeightKg: Double? = nil
    ) throws -> BlockResults {
        let workouts = [first, last].enumerated().map { number, sets in
            let date = Date(timeIntervalSince1970: Double(number + 1) * 86_400)
            let position = WorkoutPosition(block: 1, week: number + 1, day: 1)
            var draft = WorkoutDraft(position: position, startedAt: date, entries: [])
            draft.bodyWeightKg = bodyWeightKg
            return WorkoutLog(
                position: position, startedAt: date, finishedAt: date,
                exercises: [ExerciseLog(exerciseID: id, sets: sets.map { SetLog(count: $0.0, weightKg: $0.1) })],
                record: draft.log(finishedAt: date).record)
        }
        return BlockResults(block: 1, workouts: workouts, catalog: catalog)
    }
}
