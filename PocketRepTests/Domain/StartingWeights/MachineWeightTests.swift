import Foundation
import Testing
@testable import PocketRep

struct MachineWeightTests {
    private let rules: TrainingRules
    private let progression: ProgressionRules

    init() throws {
        rules = try .test()
        progression = try NextWorkoutBuilder.test().progression
    }

    private func suggest(_ id: Exercise.ID, _ sets: [[(Int, Double?)]], machine: Int = 1, step: Double? = nil) throws -> WeightSuggestion {
        let item = PlannedExercise(exerciseID: id, sets: 2, target: 8...12, restSeconds: 90, repsInReserve: 2)
        let history = sets.map { workout in
            WorkoutLog(
                position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: .now, finishedAt: .now,
                exercises: [ExerciseLog(exerciseID: id, sets: workout.map { SetLog(count: $0.0, weightKg: $0.1) })])
        }
        return progression.weightSuggestion(
            for: .init(
                item: item, exercise: try #require(rules.catalog[id]), profile: UserProfile(), history: history, machine: machine,
                stepKg: step))
    }

    private func expect(
        _ weightSuggestion: WeightSuggestion, _ count: Int, _ weightKg: Double, _ reason: WeightSuggestion.Reason,
        _ location: SourceLocation = #_sourceLocation
    ) {
        #expect(
            weightSuggestion.count == count && weightSuggestion.weightKg == weightKg && weightSuggestion.reason == reason,
            "\(weightSuggestion)", sourceLocation: location)
    }

    @Test func aMachineStartsWithANumberUntilAWeightIsEntered() throws {
        expect(try suggest("lat-pulldown", []), 10, 20, .firstTime)
        expect(try suggest("lat-pulldown", [[(8, nil), (8, nil)]]), 10, 20, .firstTime)
        #expect(try suggest("lat-pulldown", [[(8, 12.5), (8, 12.5)]]).weightKg == 12.5)
        // The user's own machine has bigger plates.
        #expect(try suggest("machine-chest-press", [], step: 10).weightKg == 20)
    }

    @Test func aStackMovesByItsOwnStep() throws {
        let top: [(Int, Double?)] = [(13, 50), (13, 50)]
        // From 50 to 55 kg are 10%, so 13 repetitions twice in a row.
        expect(try suggest("leg-press", [top]), 10, 50, .onceMore)
        expect(try suggest("leg-press", [top, top]), 10, 55, .addWeight)
        #expect(try suggest("leg-press", [top, top], step: 2.5).weightKg == 52.5)
        // One plate is a big jump here, so more reps come first.
        expect(try suggest("leg-press", [[(12, 20), (12, 20)]]), 11, 20, .addReps)
        #expect(try suggest("torso-rotation-machine", [[(20, 20), (20, 20)]]).weightKg == 20)
    }

    /// The weight helps: progress means less of it.
    @Test(arguments: ["assisted-pull-up", "assisted-dip"])
    func helpGoesDownWithProgress(id: Exercise.ID) throws {
        #expect(try suggest(id, [[(12, 40), (12, 40)]]).weightKg == 40)
        // At 70 kg this lifts 30 kg, so 5 kg less help are a sixth more: the most repetitions, twice.
        expect(try suggest(id, [[(15, 40), (15, 40)], [(15, 40), (15, 40)]]), 10, 35, .lessHelp)
        #expect(try suggest(id, [[(14, 0), (14, 0)]]).weightKg == 0)
        let steps = WeightSteps(try #require(rules.catalog[id]))
        #expect(rules.starting.adjust(SetLog(count: 8, weightKg: 40), answer: .zeroToOne, steps: steps).weightKg == 45)
        #expect(rules.starting.adjust(SetLog(count: 8, weightKg: 40), answer: .sixOrMore, steps: steps).weightKg == 35)
        #expect(rules.starting.adjust(SetLog(count: 8, weightKg: 0), answer: .sixOrMore, steps: steps) == SetLog(count: 10, weightKg: 0))

        func log(_ kg: Double, machine: Int? = nil) -> WorkoutLog {
            WorkoutLog(
                position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: .now, finishedAt: .now,
                exercises: [ExerciseLog(exerciseID: id, sets: [SetLog(count: 8, weightKg: kg)], machine: machine)])
        }
        #expect(WorkoutSummary(workout: log(35), earlierWorkouts: [log(40)], catalog: rules.catalog).improvements.count == 1)
        #expect(WorkoutSummary(workout: log(45), earlierWorkouts: [log(40)], catalog: rules.catalog).improvements.isEmpty)
        #expect(!WorkoutSummary(workout: log(35, machine: 2), earlierWorkouts: [log(40)], catalog: rules.catalog).hasComparison)
    }

    @Test func platesAreShownPerSide() throws {
        let shown = CatalogText.app(.english), text = LoadText(load: .plates, locale: shown.locale),
            bar = LoadText(load: .barbell, locale: shown.locale)
        func kg(_ value: Double) -> String { Units.kilograms(value, locale: shown.locale) }
        #expect(text.value(40) == kg(20) && text.value(2.5) == kg(1.25))
        #expect(try shown(#require(text.detail(40))) == shown(.workoutPlatesTotal(weight: kg(40))))
        #expect(try shown(#require(bar.detail(40))) == shown(.workoutBarAndPlates(bar: kg(20), plates: kg(10))))
        #expect(bar.detail(20) == nil)
    }

    @MainActor
    @Test func anotherMachineStartsFreshAndTheOldOneComesBack() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        let index = { (workout: WorkoutViewModel) in try #require(workout.entries.firstIndex { $0.exercise.load == .stack }) }
        var workout = try user.open(1)
        workout.show(try index(workout))
        let id = try #require(workout.current?.id)
        let start = try #require(workout.current?.middle?.weightKg)
        // The warm-up.
        #expect(workout.canChangeMachine)
        workout.completeSet()
        #expect(start > 5 && workout.machine?.current == 1)
        while let weight = workout.currentSet?.weightKg, weight > 5 { workout.changeWeight(up: false) }
        for _ in 0..<3 { workout.changeWeight(up: true) }
        #expect(workout.currentSet?.weightKg == 20)
        await workout.setStep(2.5)
        workout.changeWeight(up: true)
        #expect(workout.currentSet?.weightKg == 22.5)
        // Enough repetitions to show that the next weight is possible.
        for _ in 0..<6 { workout.changeCount(up: true) }
        workout.completeSet()
        #expect(workout.asksFirstSetAnswer && !workout.canChangeMachine)
        // The next set was planned one step heavier, and moves up by one more.
        #expect(workout.currentSet?.weightKg == 27.5)
        workout.answer(.sixOrMore)
        #expect(workout.currentSet?.weightKg == 30)
        workout.completeSet()
        await workout.finish()

        user.wait(86_400)
        workout = try user.open(1)
        workout.show(try index(workout))
        #expect(workout.current?.last != nil && workout.current?.middle?.weightKg == 30)
        await workout.selectMachine(nil)
        #expect(workout.current?.last == nil && workout.current?.middle?.weightKg == start && workout.current?.machine == 2)
        #expect(workout.current?.steps.step == 5)
        await workout.selectMachine(1)
        #expect(workout.current?.middle?.weightKg == 30 && workout.current?.steps.step == 2.5)
        await workout.selectMachine(2)
        for _ in 0..<2 { workout.completeSet() }
        await workout.finish()
        #expect(try await repository.workouts().first?.exercises.first { $0.exerciseID == id }?.machine == 2)
        #expect(try await repository.load()?.machine(for: id).numbers == 1...2)
        #expect(try await repository.workouts().count == 2)
    }
}
