import Foundation
import Testing
@testable import PocketRep

/// Always sure of the same answer.
private struct FakePredictor: StrengthPredicting {
    let repsToLimit: Double
    var mayBeUsed = true
    let comparedPredictionsBeforeUse = 9

    func prediction(records: [StrengthRecord], series: String, loadKg: Double, on date: Date, isEasyWeek: Bool) -> StrengthPrediction? {
        records.contains { $0.series == series }
            ? StrengthPrediction(repsToLimit: repsToLimit, mayBeUsed: mayBeUsed, comparedPredictions: comparedPredictionsBeforeUse) : nil
    }
}

@MainActor
struct PersonalAbilityAdapterTests {
    private let catalog: ExerciseCatalog
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    init() throws { catalog = try .test() }

    private func workout(
        _ id: String, day: Int, weight: Double?, reps: Int = 8, planned: Int = 8, repsInReserveAnswer: RepsInReserveAnswer? = .two,
        machine: Int = 1,
        body: Double? = 70, done: Bool = true
    ) -> WorkoutLog {
        let date = start.addingTimeInterval(Double(day) * 86_400)
        let sets = (1...2).map { number in
            WorkoutDraft.Row(
                id: number, count: number == 2 ? reps : 8, weightKg: weight, isDone: done || number == 1, plannedCount: planned,
                plannedWeightKg: weight, doneAt: date)
        }
        var entry = WorkoutDraft.Entry(exerciseID: id, sets: sets, machine: machine, load: catalog[id]?.load)
        entry.repsInReserveAnswer = repsInReserveAnswer
        var draft = WorkoutDraft(position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: date, entries: [entry])
        draft.bodyWeightKg = body
        return draft.log(finishedAt: date)
    }

    private func records(_ history: [WorkoutLog]) -> [StrengthRecord] { StrengthLog(catalog: catalog).records(history) }

    @Test func theLogBecomesOneRecordForEachDay() throws {
        let first = try #require(records([workout("goblet-squat", day: 0, weight: 20, reps: 9)]).first)
        #expect(
            first
                == StrengthRecord(
                    series: "goblet-squat#1", date: start, loadKg: 20, reps: 9, plannedReps: 8, repsInReserve: 2, isFailed: false,
                    isEasyWeek: false))
        // Two workouts on one day are one record, whatever their order.
        var later = workout("goblet-squat", day: 0, weight: 22, repsInReserveAnswer: .many)
        later.record?.items[0].sets[1].doneAt = start.addingTimeInterval(3600)
        for history in [[later, workout("goblet-squat", day: 0, weight: 20)], [workout("goblet-squat", day: 0, weight: 20), later]] {
            #expect(records(history).map(\.loadKg) == [22] && records(history).first?.repsInReserve == nil)
        }
        #expect(records([workout("side-plank", day: 0, weight: nil)]).isEmpty)
        var old = workout("goblet-squat", day: 0, weight: 20)
        old.record = nil
        #expect(records([old]).isEmpty)
    }

    /// Fewer reps without an answer can be a set that was cut short.
    @Test func onlyAKnownFailureCounts() {
        #expect(records([workout("goblet-squat", day: 0, weight: 20, reps: 5, repsInReserveAnswer: nil)]).first?.isFailed == false)
        #expect(records([workout("goblet-squat", day: 0, weight: 20, reps: 5, repsInReserveAnswer: .zero)]).first?.isFailed == true)
        #expect(records([workout("goblet-squat", day: 0, weight: 20, reps: 8, repsInReserveAnswer: .zero)]).first?.isFailed == false)
        // Skipped sets are not the last working set.
        #expect(records([workout("goblet-squat", day: 0, weight: 20, reps: 5, repsInReserveAnswer: .one, done: false)]).first?.reps == 8)
    }

    @Test func helpIsTakenOffTheBodyWeight() {
        #expect(records([workout("assisted-dip", day: 0, weight: 30)]).first?.loadKg == 40)
        #expect(records([workout("assisted-dip", day: 0, weight: 30, body: nil)]).isEmpty)
        #expect(records([workout("assisted-dip", day: 0, weight: 80)]).isEmpty)
    }

    @Test func anotherMachineIsAnotherSeries() {
        #expect(
            records([workout("leg-press", day: 0, weight: 50), workout("leg-press", day: 2, weight: 40, machine: 2)]).map(\.series) == [
                "leg-press#1", "leg-press#2",
            ])
    }

    @Test func aCorrectedSetIsWhatTheModelSees() {
        var log = workout("goblet-squat", day: 0, weight: 20)
        log.exercises[0].sets[1] = SetLog(count: 10, weightKg: 18)
        let record = records([log.corrected(at: start)]).first
        #expect(record?.loadKg == 18 && record?.reps == 10)
    }

    // MARK: What it may do

    private func item(_ id: String) -> PlannedExercise {
        PlannedExercise(exerciseID: id, sets: 2, target: 8...12, restSeconds: 90, repsInReserve: 2)
    }

    /// However sure the model is, and whatever it expects.
    @Test func itNeverChangesAWeight() throws {
        for predictor in [
            FakePredictor(repsToLimit: 1), FakePredictor(repsToLimit: 5), FakePredictor(repsToLimit: 30),
            FakePredictor(repsToLimit: 5, mayBeUsed: false),
        ] {
            let workoutBuilder = NextWorkoutBuilder(rules: try .test(), predictor: predictor)
            var plan = try TrainingPlan.sample(UserProfile(experience: .intermediate))
            plan.schedule = WeekSchedule(days: [TrainingDay(id: 1, focus: .fullBody, exercises: [item("goblet-squat")])])
            let history = [3, 0].map { day in
                var log = workout("goblet-squat", day: day, weight: 30, reps: 15)
                log.exercises[0].sets = [SetLog(count: 15, weightKg: 30), SetLog(count: 15, weightKg: 30)]
                return log
            }
            let now = start.addingTimeInterval(6 * 86_400), day = plan.schedule.days[0],
                position = WorkoutPosition(block: 1, week: 3, day: 1)
            let personal = workoutBuilder.predictions(plan: plan, history: history, now: now)
            let rules = workoutBuilder.draft(for: day, position: position, plan: plan, history: history, personal: .none, now: now)
            var draft = workoutBuilder.draft(for: day, position: position, plan: plan, history: history, personal: personal, now: now)
            #expect(rules.entries[0].sets.first { $0.role == .middle }?.weightKg == 32)
            // The forecast is still kept beside the result.
            #expect(draft.entries[0].prediction?.repsToLimit == predictor.repsToLimit && draft.entries[0].prediction?.weightKg == 32)
            draft.entries[0].prediction = nil
            #expect(draft == rules)
        }
    }

    /// A finished set, as the version before the package saved it.
    @Test func aPredictionSavedBeforeStillLoads() throws {
        let saved = #"{"weightKg":42.5,"repsToLimit":11.25,"mayBeUsed":true,"outcomes":12,"isHeld":true}"#
        let prediction = try JSONDecoder().decode(RecordedPrediction.self, from: Data(saved.utf8))
        #expect(prediction == RecordedPrediction(weightKg: 42.5, repsToLimit: 11.25, mayBeUsed: true, outcomes: 12, isHeld: true))
        let encoded = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(prediction)) as? [String: Any])
        #expect(Set(encoded.keys) == ["weightKg", "repsToLimit", "mayBeUsed", "outcomes", "isHeld"])
    }

    /// A year of three workouts a week. The answers differ from day to day, and strength grows, stops and drops.
    @Test func aYearFollowsTheRulesAlone() async throws {
        let workoutBuilder = try NextWorkoutBuilder.test(), profile = UserProfile(experience: .intermediate)
        var plan = try TrainingPlan.sample(profile), history: [WorkoutLog] = [], stored = 0
        var numbers = SystemRandomNumberGenerator.seeded(7), strength: [String: Double] = [:]
        for workout in 0..<156 {
            let now = start.addingTimeInterval(Double(workout) * 86_400 * 7 / 3)
            if BlockProgress(plan: plan, workouts: history).nextDay == nil {
                plan = TrainingPlanEditor(rules: try .test()).startingNextBlock(plan)
            }
            let progress = BlockProgress(plan: plan, workouts: history)
            let day = try #require(progress.nextDay),
                position = WorkoutPosition(block: plan.block, week: progress.currentWeek ?? 1, day: day.id)
            let personal = workoutBuilder.predictions(plan: plan, history: history, now: now)
            let rules = workoutBuilder.draft(for: day, position: position, plan: plan, history: history, personal: .none, now: now)
            var draft = workoutBuilder.draft(for: day, position: position, plan: plan, history: history, personal: personal, now: now)
            for index in draft.entries.indices {
                let entry = draft.entries[index], isHelp = entry.load == .assistance
                #expect(entry.sets == rules.entries[index].sets && entry.prediction?.isHeld != true)
                if entry.prediction != nil { stored += 1 }
                let trend = workout < 60 ? 1.01 : workout < 100 ? 1.0 : 0.995
                for set in entry.sets.indices {
                    if entry.sets[set].weightKg == nil, entry.load != .bodyweight {
                        draft.entries[index].sets[set].weightKg = isHelp ? 30 : 20
                    }
                    let weight = max(draft.entries[index].sets[set].weightKg.map { isHelp ? 70 - $0 : $0 } ?? 1, 0.5)
                    let ability = strength[entry.exerciseID, default: weight * 1.4]
                    let limit = max(Int(30 * (ability * Double.random(in: 0.95...1.05, using: &numbers) / weight - 1)), 1)
                    let count = min(draft.entries[index].sets[set].count, limit)
                    draft.entries[index].sets[set].count = count
                    draft.entries[index].sets[set].isDone = true
                    draft.entries[index].sets[set].doneAt = now
                    draft.entries[index].repsInReserveAnswer = RepsInReserveAnswer(rawValue: min(limit - count, 4))
                    if set == entry.sets.count - 1 { strength[entry.exerciseID] = ability * trend }
                }
            }
            history.insert(draft.log(finishedAt: now), at: 0)
        }
        #expect(stored > 0)
    }

    @Test func fiveYearsAreReadQuickly() throws {
        let workoutBuilder = try NextWorkoutBuilder.test(), plan = try TrainingPlan.sample(UserProfile(experience: .intermediate))
        let ids = plan.schedule.days.map { $0.exercises.map(\.exerciseID) }
        let history = (0..<780).reversed().map { workout -> WorkoutLog in
            let date = start.addingTimeInterval(Double(workout) * 86_400 * 7 / 3)
            var draft = WorkoutDraft(
                position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: date,
                entries: ids[workout % ids.count].map { id in
                    var entry = WorkoutDraft.Entry(
                        exerciseID: id,
                        sets: [
                            WorkoutDraft.Row(
                                id: 1, count: 8 + workout % 3, weightKg: 20 + Double(workout / 40), isDone: true, plannedCount: 8,
                                doneAt: date)
                        ], machine: 1, load: catalog[id]?.load)
                    entry.repsInReserveAnswer = RepsInReserveAnswer(rawValue: workout % 4)
                    return entry
                })
            draft.bodyWeightKg = 70
            return draft.log(finishedAt: date)
        }
        var result = PersonalPredictions.none
        let time = ContinuousClock().measure {
            result = workoutBuilder.predictions(plan: plan, history: history, now: start.addingTimeInterval(780 * 86_400 * 7 / 3))
        }
        print("ORDER five years: \(time), \(result.bySeries.count) answers, \(result.status)")
        #expect(result.bySeries.count > 5 && time < .seconds(20))
    }

    // MARK: In the app

    @Test func theQuestionIsOptionalAndTheAnswerIsStored() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        #expect(!workout.asksRepsInReserve)
        while workout.currentSet != nil { workout.completeSet() }
        #expect(workout.asksRepsInReserve && !workout.asksFirstSetAnswer && workout.repsInReserveAnswer == nil)
        workout.answer(.one)
        workout.answer(.three)
        #expect(workout.repsInReserveAnswer == .three)
        workout.answer(.three)
        #expect(workout.repsInReserveAnswer == nil)
        workout.answer(.two)
        // A set that is opened again takes the answer away.
        let middle = try #require(workout.current?.middle?.id)
        workout.undoSet(middle)
        #expect(workout.repsInReserveAnswer == nil && !workout.asksRepsInReserve)
        workout.completeSet()
        workout.answer(.many)
        let id = try #require(workout.current?.id), rest = workout.restEndsAt
        #expect(rest != nil || workout.nextIndex == nil)
        workout.goToNext()
        await workout.finish()
        let sets = try #require(user.store.workouts.first?.record?.items.first { $0.exerciseID == id }).sets.filter { $0.kind == .working }
        #expect(sets.filter { $0.repsInReserveAnswer != nil }.map(\.role) == [.middle] && sets.contains { $0.repsInReserveAnswer == .many })
    }

    @Test func thePredictionIsKeptBesideTheResult() async throws {
        let workoutBuilder = try NextWorkoutBuilder.test()
        let store = TrainingStore(
            plan: try .sample(UserProfile(experience: .intermediate)), repository: try SwiftDataTrainingRepository.inMemory(),
            editor: TrainingPlanEditor(rules: try .test()), logger: .test,
            predict: { workoutBuilder.predictions(plan: $0, history: $1, now: $2) })
        await store.load()
        var date = Date.now.addingTimeInterval(-20 * 86_400)
        let workoutCoordinator = WorkoutCoordinator(store: store, workoutBuilder: workoutBuilder, alerts: FakeRestAlerts(), now: { date })
        for _ in 0..<4 {
            await store.finishPredicting()
            workoutCoordinator.active = nil
            workoutCoordinator.open(try #require(store.progress.nextDay))
            let workout = try #require(workoutCoordinator.active)
            repeat {
                while workout.currentSet != nil { workout.completeSet() }
                if workout.asksRepsInReserve { workout.answer(.two) }
                workout.goToNext()
            } while workout.current?.isDone == false
            await workout.finish()
            date += 3 * 86_400
        }
        let items = try #require(store.workouts.first?.record).items
        #expect(
            items.contains { $0.prediction != nil }
                && items.allSatisfy { $0.prediction?.mayBeUsed != true && $0.prediction?.isHeld != true })
        #expect(try #require(store.workouts.last?.record).items.allSatisfy { $0.prediction == nil })
        await store.finishPredicting()
        guard case .learning(let checked) = store.predictions.status else { Issue.record("not learning"); return }
        #expect(checked > 0 && checked < PersonalAbilityAdapter().comparedPredictionsBeforeUse)
    }

    @Test func everyStateHasItsText() throws {
        for language in AppLanguage.allCases {
            let needed = PersonalAbilityAdapter().comparedPredictionsBeforeUse
            let texts =
                try [PersonalStatus.learning(checked: 3), .notBetter, .moreAccurate].map {
                    try CatalogText.app(language)($0.text(needed: needed))
                } + RepsInReserveAnswer.allCases.map { try CatalogText.app(language)($0.title) }
            #expect(Set(texts).count == 8 && texts[0].contains("3") && texts[0].contains("\(needed)"))
        }
    }
}

private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state ^ (state >> 31)
    }
}

private extension SystemRandomNumberGenerator {
    static func seeded(_ seed: UInt64) -> Seeded { Seeded(state: seed) }
}
