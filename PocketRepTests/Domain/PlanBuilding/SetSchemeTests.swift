import Foundation
import Testing
@testable import PocketRep

/// The examples that came with the rules for sets.
struct SetSchemeTests {
    private struct Fixture: Decodable { let testCases: [Example] }
    private struct Example: Decodable {
        struct Row: Decodable { let kind: String, kg: Double, reps: Int }
        let exercise: String, bodyWeight: Double, age: Int, referenceKg: Double, mode: String, sets: [Row]
    }

    private static let exampleCount = 180
    private static let enoughForTheBiggestStep = 3
    /// The examples use a shorter name for this one.
    private static let otherNames = ["dumbbell-press": "dumbbell-bench-press"]
    private let rules: TrainingRules

    init() throws { rules = try .test() }

    private func examples() throws -> [Example] {
        let file = ProjectFolder.fixtures.appending(path: "set-schemes.json")
        return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: file)).testCases
    }

    /// Done some workouts ago with many repetitions left, and other exercises since then: exactly the rising sets of the file.
    @Test(arguments: [Experience.intermediate, .advanced])
    func anExerciseDoneBeforeRisesAsInTheFile(experience: Experience) throws {
        let workoutBuilder = try NextWorkoutBuilder.test()
        for example in try examples() where example.mode == "rising" {
            let exercise = try #require(rules.catalog[Self.otherNames[example.exercise] ?? example.exercise])
            let other = try #require(rules.catalog.exercises.first { $0.id != exercise.id })
            let sides = exercise.load.rules.entry == .perSide ? 2.0 : 1,
                profile = UserProfile(age: example.age, weightKg: example.bodyWeight, goal: .muscle, experience: experience)
            let weight = example.referenceKg * sides,
                reps = rules.scheme.usualReps(of: exercise.id, for: .init(age: example.age, goal: .muscle)) + Self.enoughForTheBiggestStep
            func workout(_ id: Exercise.ID, day: Int) -> WorkoutLog {
                let roles: [SetRole] = [.first, .middle, .last]
                let sets = roles.map {
                    WorkoutRecord.SetRecord(
                        kind: .working, role: $0, plannedCount: reps, count: reps, weightKg: weight, outcome: .done,
                        repsInReserveAnswer: $0 == .middle ? .many : nil)
                }
                return WorkoutLog(
                    position: WorkoutPosition(block: 1, week: 1, day: day), startedAt: .now, finishedAt: .now,
                    exercises: [ExerciseLog(exerciseID: id, sets: roles.map { _ in SetLog(count: reps, weightKg: weight) })],
                    record: WorkoutRecord(items: [.init(exerciseID: id, machine: 1, sets: sets)]))
            }
            let item = PlannedExercise(
                exerciseID: exercise.id, sets: rules.scheme.workingSets, target: 8...12, restSeconds: 90, repsInReserve: 2)
            let next = workoutBuilder.weightSuggestion(
                for: item, exercise: exercise, plan: try .sample(profile),
                history: [workout(other.id, day: 3), workout(other.id, day: 2), workout(exercise.id, day: 1)],
                loadReduction: nil, now: .now)
            // A step that is too big keeps the weight, in the file as well.
            let isHeavier = try #require(example.sets.last).kg != example.referenceKg
            #expect(next.mode == (isHeavier ? .rising : .hold) && next.weightKg == weight, "\(example.exercise)")
            let made = next.sets.map {
                "\($0.kind == .warmUp ? "warmup" : "work") \(($0.weightKg ?? 0) / sides) \($0.count - ($0.kind == .warmUp || ($0.role == .last && isHeavier) ? 0 : next.extraReps))"
            }
            #expect(
                made == example.sets.map { "\($0.kind) \($0.kg) \($0.reps)" }, "\(example.exercise) \(example.referenceKg) \(example.age)")
        }
    }

    @Test func theHeavierLastSetHasTheRepetitionsOfTheFile() throws {
        let steps = WeightSteps(.barbell), reps = rules.scheme.reps
        let barbell = try #require(reps.strengthGoalBarbell.exercises?.sorted().first { rules.catalog[$0]?.load == .barbell })
        let small = try #require(reps.smallMuscle.exercises?.sorted().first)
        func last(_ id: Exercise.ID, _ age: Int, _ goal: Goal) -> Int? {
            rules.scheme.sets(
                of: id, weightKg: 60, mode: .rising, count: rules.scheme.workingSets, person: .init(age: age, goal: goal), steps: steps
            ).last?.count
        }
        let older = rules.scheme.older
        #expect(
            last(barbell, 30, .strength) == reps.strengthGoalBarbell.rising.last && last(barbell, 30, .muscle) == reps.compound.rising.last)
        #expect(last(small, 30, .strength) == reps.smallMuscle.rising.last)
        #expect(
            last(barbell, older.fromAge, .strength) == older.lastSetReps && last(barbell, older.fromAge - 1, .strength) != older.lastSetReps
        )
    }

    /// The numbers that came with the rules, and one between them.
    @Test(arguments: [(0.05, 12), (0.1, 13), (0.12, 14), (0.15, 15), (0.2, 17)])
    func aBiggerStepNeedsMoreRepetitions(share: Double, reps: Int) {
        #expect(rules.scheme.readyReps(usual: 10, stepShare: share) == reps)
        // From real weights, where a share is never exact.
        for weight in [10.0, 25, 37.5, 60, 97.5] {
            #expect(rules.scheme.readyReps(usual: 10, stepShare: (weight + weight * share - weight) / weight) == reps)
        }
    }

    @Test func thereAreAlwaysTwoRepetitionsToSpare() {
        for usual in [8, 10, 12] {
            #expect(rules.scheme.readyReps(usual: usual, stepShare: 0.001) == usual + rules.scheme.progression.fewestRepsInReserve)
        }
        // Exactly a whole number: 30 × (1.1 × 1.0 − 1) = 3.
        #expect(rules.scheme.readyReps(usual: 1, stepShare: 0.1) == 3)
    }

    @Test func theWarmUpIsLighterThanTheFirstSet() throws {
        for exercise in rules.catalog.exercises where exercise.usesWeight {
            for step in exercise.load.rules.stepChoicesKg.map(Optional.some) + [nil] {
                let steps = WeightSteps(exercise, step: step)
                for weight in stride(from: steps.lowestToLift, through: 60, by: 0.5) where weight > 0 {
                    for mode in [SetMode.hold, .rising, .easier] {
                        let sets = rules.scheme.sets(
                            of: exercise.id, weightKg: weight, mode: mode, count: rules.scheme.workingSets,
                            person: .init(age: 30, goal: .muscle), steps: steps)
                        let warmUp = try #require(sets[0].weightKg), first = try #require(sets[1].weightKg)
                        #expect(steps.isHelp ? warmUp > first : warmUp < first, "\(exercise.id) \(weight) \(mode)")
                    }
                }
            }
        }
    }

    @Test func everyExampleHasTheWeightsAndRepetitionsOfTheFile() throws {
        let examples = try examples()
        #expect(examples.count == Self.exampleCount)
        for (index, example) in examples.enumerated() {
            let exercise = try #require(rules.catalog[Self.otherNames[example.exercise] ?? example.exercise])
            // The file counts plates on one side, the app all of them.
            let sides = exercise.load.rules.entry == .perSide ? 2.0 : 1
            let mode: SetMode =
                switch example.mode {
                case "rising", "short": .rising
                case "gentle": .easier
                default: .hold
                }
            // A gentle example names the usual weight, and its sets are one step lighter.
            let steps = WeightSteps(exercise, bodyWeightKg: example.bodyWeight), reference = example.referenceKg * sides
            let weight = mode == .easier ? rules.scheme.lighter(reference, steps) : reference
            let sets = rules.scheme.sets(
                of: exercise.id, weightKg: weight, mode: mode, count: rules.scheme.workingSets,
                person: .init(age: example.age, goal: .muscle), steps: steps)
            let made = sets.map { "\($0.kind == .warmUp ? "warmup" : "work") \(($0.weightKg ?? 0) / sides) \($0.count)" }
            let expected = example.sets.map { "\($0.kind) \($0.kg) \($0.reps)" }
            #expect(made == expected, "\(index) \(example.exercise) \(example.mode) \(example.referenceKg)")
        }
    }

    /// The example of the user: a light warm-up, then rising weights and the fewest repetitions at the end.
    @Test func weightRisesAndRepetitionsFall() throws {
        for exercise in rules.catalog.exercises where exercise.usesWeight {
            let steps = WeightSteps(exercise, bodyWeightKg: 120)
            for start in [30.0, 40, 50, 60, 80] {
                let sets = rules.scheme.sets(
                    of: exercise.id, weightKg: start, mode: .rising, count: rules.scheme.workingSets, person: .init(age: 30, goal: .muscle),
                    steps: steps)
                let working = sets.dropFirst(), weights = working.compactMap(\.weightKg), counts = working.map(\.count)
                #expect(sets.count == rules.scheme.workingSets + 1 && sets[0].kind == .warmUp && working.allSatisfy { $0.kind == .working })
                #expect(
                    weights == (steps.isHelp ? weights.sorted(by: >) : weights.sorted()) && counts == counts.sorted(by: >),
                    "\(exercise.id) \(start)")
                #expect(weights[1] == start)
            }
        }
    }

    /// Outside easier workouts, for everybody and on every real weight.
    @Test(arguments: [30, 65, 80], Goal.allCases)
    func noSetIsLikeTheOneBefore(age: Int, goal: Goal) {
        for exercise in rules.catalog.exercises where exercise.usesWeight {
            for bodyWeight in [60.0, 120] {
                let steps = WeightSteps(exercise, bodyWeightKg: bodyWeight)
                for weight in stride(from: steps.lowestToLift, through: 100, by: 0.5) {
                    for mode in [SetMode.hold, .rising] {
                        for extraReps in [-2, 0, 5] {
                            let working = rules.scheme.sets(
                                of: exercise.id, weightKg: weight, mode: mode, count: rules.scheme.workingSets, extraReps: extraReps,
                                person: .init(age: age, goal: goal), steps: steps
                            ).filter { $0.kind == .working }
                            let isOlder = age >= rules.scheme.older.fromAge
                            // The one exception: fewer repetitions on purpose, where nobody this old goes below the floor.
                            let mayBeEqual = isOlder && extraReps < 0
                            #expect(
                                zip(working, working.dropFirst()).allSatisfy { mayBeEqual ? $0.count >= $1.count : $0.count > $1.count },
                                "\(exercise.id) \(weight) \(mode) \(extraReps)")
                            if isOlder {
                                #expect(working.allSatisfy { $0.count >= rules.scheme.older.lastSetReps })
                            }
                        }
                    }
                }
            }
        }
    }

    /// At the lowest weight nothing is lighter. The first set is then only a little longer.
    @Test(arguments: [("goblet-squat", Goal.muscle, [11, 10, 8]), ("dumbbell-lateral-raise", .muscle, [13, 12, 10])])
    func withoutALighterStepTheFirstSetIsOneLonger(id: Exercise.ID, goal: Goal, counts: [Int]) throws {
        #expect(try holdSetsAtTheLowestWeight(of: id, goal) == counts)
    }

    @Test func aBarbellForStrengthStartsWithNineThere() throws {
        #expect(try holdSetsAtTheLowestWeight(of: "back-squat", .strength) == [9, 8, 6])
    }

    private func holdSetsAtTheLowestWeight(of id: Exercise.ID, _ goal: Goal) throws -> [Int] {
        let steps = WeightSteps(try #require(rules.catalog[id]))
        let sets = rules.scheme.sets(
            of: id, weightKg: steps.lowestToLift, mode: .hold, count: rules.scheme.workingSets, person: .init(age: 30, goal: goal),
            steps: steps
        ).filter { $0.kind == .working }
        #expect(Set(sets.map(\.weightKg)) == [steps.lowestToLift])
        return sets.map(\.count)
    }

    @Test func heavyDumbbellsComeInStepsOfTwo() {
        let steps = WeightSteps(.dumbbells)
        #expect([8.0, 9, 10, 12, 14].map { steps.harder($0) } == [9, 10, 12, 14, 16])
        #expect([16.0, 14, 12, 10, 9].map { steps.easier($0) } == [14, 12, 10, 9, 8])
        // An odd weight the user has goes to a real one with the next change.
        #expect(steps.harder(13) == 14 && steps.easier(13) == 12 && steps.harder(11) == 12 && steps.easier(11) == 10)
        #expect(steps.getsCoarser(after: 10) && !steps.getsCoarser(after: 9) && !steps.getsCoarser(after: 12))
    }

    @Test func aFileWithUnsafeNumbersIsRefused() throws {
        let file = try #require(Bundle.main.url(forResource: ResourceNames.setSchemes, withExtension: "json"))
        let good = try String(contentsOf: file, encoding: .utf8)
        #expect(throws: Never.self) { try JSONFileLoader<SetScheme>.decode(Data(good.utf8)) }
        for (old, new) in [(#""largestUp": 0.2"#, #""largestUp": 0.9"#), (#""share": \#(rules.scheme.warmUp.share)"#, #""share": 1.5"#)] {
            #expect(good.contains(old))
            #expect(throws: DecodingError.self) { try JSONFileLoader<SetScheme>.decode(Data(good.replacing(old, with: new).utf8)) }
        }
    }
}
