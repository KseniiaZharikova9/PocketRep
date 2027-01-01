import Foundation
import Testing
@testable import PocketRep

@MainActor
struct HistoryTests {
    private let catalog: ExerciseCatalog
    init() throws { catalog = try .test() }

    private func workout(_ day: Double, _ id: Exercise.ID, _ sets: [SetLog], machine: Int? = nil, block: Int = 1) -> WorkoutLog {
        let date = Date(timeIntervalSince1970: day * 86_400)
        return WorkoutLog(
            position: WorkoutPosition(block: block, week: 1, day: 1), startedAt: date, finishedAt: date,
            exercises: [ExerciseLog(exerciseID: id, sets: sets, machine: machine)])
    }

    @Test func theLineHasTheBestSetOfEveryWorkoutOldestFirst() throws {
        let logs = [
            workout(3, "leg-press", [SetLog(count: 8, weightKg: 60)]),
            workout(2, "leg-press", [SetLog(count: 12, weightKg: 40), SetLog(count: 8, weightKg: 60)]),
            workout(1, "leg-press", [SetLog(count: 10, weightKg: 40)]),
        ]
        let legPress = try #require(catalog["leg-press"])
        let history = try #require(ExerciseHistory(legPress, workouts: logs))
        #expect(history.results(machine: 1).map(\.best.weightKg) == [40, 60, 60])
        #expect(history.record(machine: 1)?.workout == logs[1].id && history.showsWeight(machine: 1))
        // With one weight the repetitions are what changes.
        #expect(ExerciseHistory(legPress, workouts: Array(logs.prefix(1)))?.showsWeight(machine: 1) == false)
        #expect(catalog["plank"].map { ExerciseHistory($0, workouts: logs) == nil } == true)
    }

    @Test func twoMachinesAreNeverOnOneLine() throws {
        let logs = [
            workout(2, "leg-press", [SetLog(count: 8, weightKg: 100)], machine: 2),
            workout(1, "leg-press", [SetLog(count: 8, weightKg: 40)]),
        ]
        let legPress = try #require(catalog["leg-press"])
        let history = try #require(ExerciseHistory(legPress, workouts: logs))
        #expect(history.machines == [2, 1] && history.results(machine: 1).count == 1 && history.results(machine: 2).count == 1)
        #expect(BlockResults(block: 1, workouts: logs, catalog: catalog).improvements.isEmpty)
    }

    @Test func lessHelpIsTheRecord() throws {
        let exercise = try #require(catalog.exercises.first { $0.load == .assistance })
        let logs = [workout(2, exercise.id, [SetLog(count: 8, weightKg: 20)]), workout(1, exercise.id, [SetLog(count: 8, weightKg: 35)])]
        #expect(ExerciseHistory(exercise, workouts: logs)?.record(machine: 1)?.best.weightKg == 20)
    }

    @Test func allExercisesTogetherMatchEachOneAlone() throws {
        let logs = [
            workout(3, "leg-press", [SetLog(count: 8, weightKg: 60)], machine: 2), workout(2, "plank", [SetLog(count: 30, weightKg: nil)]),
            workout(1, "leg-press", [SetLog(count: 10, weightKg: 40)]),
        ]
        let all = ExerciseHistory.all(in: logs, catalog: catalog)
        #expect(all.map(\.id) == ["leg-press", "plank"])
        for history in all {
            let alone = try #require(ExerciseHistory(history.exercise, workouts: logs))
            #expect(history.machines == alone.machines)
            for machine in alone.machines { #expect(history.results(machine: machine) == alone.results(machine: machine)) }
        }
    }

    @Test func theExerciseResultsFollowTheLog() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let model = HistoryViewModel(store: user.store, catalog: catalog)
        await model.updateExercises()
        #expect(model.exercises.isEmpty)
        _ = try await user.train()
        await model.updateExercises()
        #expect(Set(model.exercises.map(\.id)) == Set(user.store.workouts.flatMap(\.exercises).map(\.exerciseID)))
        #expect(await user.store.delete(try #require(user.store.workouts.first?.id)))
        await model.updateExercises()
        #expect(model.exercises.isEmpty)
    }

    @Test func aMonthHasOnlyItsWorkoutsAndADayOpensItsFirstOne() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Dublin"))
        func log(_ month: Int, _ day: Int, hour: Int) throws -> WorkoutLog {
            let date = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)))
            return WorkoutLog(position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: date, finishedAt: date, exercises: [])
        }
        let logs = [
            try log(4, 1, hour: 0), try log(3, 31, hour: 23), try log(3, 29, hour: 18), try log(3, 29, hour: 9), try log(2, 28, hour: 9),
        ]
        let month = HistoryMonth(containing: logs[1].finishedAt, log: logs, calendar: calendar)
        #expect(month.workouts.map(\.id) == logs[1...3].map(\.id))
        let trained = month.grid.days.compactMap(\.self).compactMap { month.workout(on: $0)?.id }
        #expect(trained == [logs[3].id, logs[1].id])
    }

    @Test func theBlockResultsCountOnlyTheirBlock() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        for _ in 0..<(PlanConstants.weeksInTrainingBlock * 3) { _ = try await user.train() }
        let results = BlockResults(block: 1, workouts: user.store.workouts, catalog: catalog)
        #expect(user.store.progress.currentWeek == nil && results.finishedWorkouts == 18 && !results.improvements.isEmpty)
        #expect(results.sets == user.store.workouts.flatMap(\.exercises).map(\.sets.count).reduce(0, +))
        #expect(BlockResults(block: 2, workouts: user.store.workouts, catalog: catalog).finishedWorkouts == 0)
        // New answers before the next block keep every workout.
        let changed = try #require(user.store.preview([.days(4)], on: user.date))
        #expect(await user.store.apply(changed))
        #expect(user.store.workouts.count == 18 && user.store.progress.currentWeek == 1)
        #expect(!ExerciseHistory.all(in: user.store.workouts, catalog: catalog).isEmpty)
    }

    @Test func aCorrectedWorkoutIsSavedAndADeletedOneOpensAgain() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        _ = try await user.train()
        var log = try #require(user.store.workouts.first)
        log.exercises[0].sets[0] = SetLog(count: 7, weightKg: 12)
        #expect(await user.store.update(log))
        #expect(try await repository.workouts().first?.exercises[0].sets[0] == SetLog(count: 7, weightKg: 12))
        #expect(user.store.progress.nextDay?.id == 2)
        #expect(await user.store.delete(log.id))
        #expect(try await repository.workouts().isEmpty && user.store.progress.nextDay?.id == 1)
    }

    /// Only its results go away. The week, the next day and everything after it stay, also after a restart.
    @Test func theDeletionOfAnOlderWorkoutLeavesThePlanWhereItIs() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        for _ in 0..<7 { _ = try await user.train() }
        #expect(user.store.progress.currentWeek == 3 && user.store.progress.nextDay?.id == 2)
        let first = try #require(user.store.workouts.last), newest = try #require(user.store.workouts.first)
        #expect(!user.store.opensAgainWhenDeleted(first.id) && user.store.opensAgainWhenDeleted(newest.id))
        #expect(await user.store.delete(first.id))
        #expect(user.store.workouts.count == 6 && user.store.progress.currentWeek == 3 && user.store.progress.nextDay?.id == 2)
        let saved: TrainingPlan = try #require(try await repository.load())
        let reopened = try await TrainingScenario(repository: repository, plan: saved)
        #expect(reopened.store.progress.currentWeek == 3 && reopened.store.progress.nextDay?.id == 2)

        // It can be looked at, but not started, because the week is over.
        let day = try #require(user.store.plan.schedule.days.first { $0.id == first.position.day })
        let model = TrainingDayViewModel(
            day: day, week: first.position.week, plan: user.store.plan, history: user.store.workouts, workoutBuilder: try .test(),
            now: user.date)
        #expect(model.isDeleted && !model.canStart && model.rows.allSatisfy { $0.weightSuggestion == nil })

        // The newest one is open again, as before.
        #expect(await user.store.delete(newest.id))
        #expect(user.store.progress.currentWeek == 3 && user.store.progress.nextDay?.id == 1)
    }

    /// The workout in progress goes on from the one before it.
    @Test func aWorkoutDeletedDuringTheNextOneDoesNotOpenAgain() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        _ = try await user.train()
        let workout = try user.open()
        workout.completeSet()
        #expect(await user.store.delete(try #require(user.store.workouts.first?.id)))
        #expect(user.store.progress.nextDay?.id == 2)
    }

    private func grid(_ month: Int, _ day: Int, _ calendar: Calendar) throws -> MonthGrid {
        MonthGrid(containing: try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day))), calendar: calendar)
    }

    @Test(arguments: [1, 2]) func aMonthStartsUnderItsWeekday(firstWeekday: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Dublin"))
        calendar.firstWeekday = firstWeekday
        // 1 December 2026 is a Tuesday.
        let grid = try self.grid(12, 30, calendar)
        #expect(grid.days.prefix { $0 == nil }.count == 3 - firstWeekday && grid.days.compactMap(\.self).count == 31)
        // A month with a clock change has every day once.
        let march = try self.grid(3, 15, calendar)
        #expect(Set(march.days.compactMap(\.self).map { calendar.component(.day, from: $0) }).count == 31)
    }

    @Test func oneTapStaysInsideTheLimits() throws {
        let steps = WeightSteps(try #require(catalog["leg-press"]), step: 5)
        #expect(SetLimits.weight(nil, up: false, steps: steps) == nil)
        #expect(SetLimits.weight(500, up: true, steps: steps) == 500)
        #expect(SetLimits.count(1, up: false, isTimed: false) == 1 && SetLimits.count(30, up: true, isTimed: true) == 35)
    }

    /// Labels stay short within a year, and name the year as soon as there are two.
    @Test(arguments: [
        ("2026-03-01", "2026-12-30", ChartDateDetail.dayAndMonth), ("2026-12-20", "2027-01-10", .dayMonthAndYear),
        ("2026-06-01", "2027-06-01", .monthAndYear), ("2026-06-01", "2031-06-01", .monthAndYear),
    ])
    func theChartNamesTheYearWhenThereAreTwo(first: String, last: String, detail: ChartDateDetail) throws {
        let style = Date.ISO8601FormatStyle().year().month().day()
        let start = try style.parse(first), end = try style.parse(last)
        #expect(ChartDateDetail(from: start, to: end, calendar: .current) == detail)
        let year = try #require(last.split(separator: "-").first)
        for language in AppLanguage.allCases {
            #expect(end.formatted(detail.format.locale(language.locale)).contains(year) == (detail != .dayAndMonth))
            #expect(end.formatted(detail.formatOfOneDay.locale(language.locale)).contains(year) == (detail != .dayAndMonth))
        }
    }
}
