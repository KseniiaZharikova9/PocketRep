import Foundation
import Testing
@testable import PocketRep

/// The workout screen asks for its numbers again after every tap, so a log of years must not make that slower. Counts work, not seconds.
@MainActor
struct LongLogTests {
    private static let daysBetweenWorkouts = 2.0

    private let days = CountingDays()
    private let builder: NextWorkoutBuilder
    private let plan: TrainingPlan

    init() throws {
        builder = NextWorkoutBuilder(rules: try .test(), predictor: PersonalAbilityAdapter(), dayCounter: days)
        plan = try .sample()
    }

    private var now: Date { Date(timeIntervalSince1970: 1_800_000_000) }

    /// Newest first, all as suggested.
    private func history(_ count: Int, pauseInDays: Double = 0) throws -> [WorkoutLog] {
        let day = try #require(plan.schedule.days.first)
        return (1...count).map { number in
            let pause = number > count / 2 ? pauseInDays : 0
            let date = now.addingTimeInterval(-(Double(number) * Self.daysBetweenWorkouts + pause) * TimeConstants.secondsPerDay)
            var draft = builder.draft(
                for: day, position: WorkoutPosition(block: count - number, week: 1, day: day.id), plan: plan, history: [], personal: .none,
                now: date)
            draft.markAllDone()
            return draft.log(finishedAt: date)
        }
    }

    private func questionsToTheCalendar(_ history: [WorkoutLog]) throws -> Int {
        let day = try #require(plan.schedule.days.first), before = days.count
        let reduction = builder.loadReduction(plan: plan, history: history, now: now)
        _ = builder.weightSuggestions(for: day, plan: plan, history: history, loadReduction: reduction, now: now)
        return days.count - before
    }

    @Test func aLogOfYearsAsksTheCalendarNoMoreThanAShortOne() throws {
        #expect(try questionsToTheCalendar(history(800)) == questionsToTheCalendar(history(8)))
        #expect(try questionsToTheCalendar(history(800)) == 0)
    }

    @Test func onlyRealPausesAreCounted() throws {
        let short = try questionsToTheCalendar(history(8, pauseInDays: 21))
        #expect(short > 0)
        #expect(try questionsToTheCalendar(history(800, pauseInDays: 21)) == short)
    }

    @Test func resultsBehindTheLastWeightAreNotRead() throws {
        let log = try history(800), exercise = try #require(builder.catalog["leg-press"])
        let item = PlannedExercise(exerciseID: exercise.id, sets: 3, target: 8...12, restSeconds: 90, repsInReserve: 2)
        func workout(_ index: Int) -> WorkoutLog {
            WorkoutLog(
                position: log[index].position, startedAt: log[index].startedAt, finishedAt: log[index].finishedAt,
                exercises: [ExerciseLog(exerciseID: exercise.id, sets: [SetLog(count: 10, weightKg: index < 5 ? 60 : 55)])])
        }
        let situation = ProgressionRules.Situation(
            item: item, exercise: exercise, profile: plan.profile, history: log.indices.map(workout))
        var read = 0
        let results = situation.latestResults { _ in
            read += 1
            return true
        }
        // The five at this weight, and the one before them.
        #expect(read == 6 && results.map(\.weightKg) == [60, 60, 60, 60, 60, 55])
    }
}
