import Foundation
import Testing
@testable import PocketRep

/// Breaks, with a real store and a clock that moves by calendar days.
@MainActor
struct BreakRulesTests {
    private let workoutBuilder: NextWorkoutBuilder
    init() throws { workoutBuilder = try .test() }

    private func user(_ profile: UserProfile = UserProfile(), workouts: Int = 4) async throws -> TrainingScenario {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory(), plan: try .sample(profile))
        for _ in 0..<workouts { _ = try await user.train() }
        user.wait(-3 * 86_400)
        return user
    }

    private func loadReduction(_ user: TrainingScenario) -> LoadReduction? {
        workoutBuilder.loadReduction(plan: user.store.plan, history: user.store.workouts, now: user.date)
    }
    private func question(_ user: TrainingScenario) -> BreakRules.Question? {
        workoutBuilder.breaks.question(plan: user.store.plan, history: user.store.workouts, now: user.date)
    }

    @Test func aFirstWorkoutAndShortPausesAskNothing() async throws {
        let new = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        new.wait(200 * 86_400)
        #expect(question(new) == nil && loadReduction(new) == nil)
        for days in [2, 5, 6] {
            let user = try await user()
            let next = user.store.progress.nextDay?.id
            user.wait(Double(days) * 86_400)
            #expect(question(user) == nil && loadReduction(user) == nil && user.store.progress.nextDay?.id == next, "\(days)")
        }
    }

    @Test(arguments: [(7, 1.0), (13, 1), (14, 0.9), (27, 0.9), (30, 0.8), (90, 0.7), (200, 1)])
    func longerBreaksMakeTheNextWorkoutEasier(days: Int, load: Double) async throws {
        let user = try await user()
        user.wait(Double(days) * 86_400)
        #expect(question(user)?.days == days && question(user)?.isLong == (days >= 14))
        let loadReduction = try #require(loadReduction(user))
        #expect(
            loadReduction.loadShare == load && loadReduction.setShare == 1 && (loadReduction.isEasierWorkout == true) == (days >= 14)
                && loadReduction.isRestart == (days >= 182))
        let old = Dictionary(user.store.workouts.flatMap(\.exercises).map { ($0.exerciseID, $0.sets.compactMap(\.weightKg).max() ?? 0) }) {
            max($0, $1)
        }
        for entry in try user.open().entries {
            guard let weight = entry.working.first?.weightKg, let before = old[entry.id], before > 0 else { continue }
            #expect(weight <= before, "\(entry.id)")
            // A light stack has no plate in between. There fewer repetitions make it easier.
            if (14..<182).contains(days), workoutBuilder.scheme.lighter(before, entry.steps) != before {
                #expect(weight < before, "\(entry.id)")
            }
        }
    }

    /// Trained in the calendar sense: a late evening and an early morning are one day apart.
    @Test func calendarDaysCountInTheUsersTimeZone() throws {
        var calendar = Calendar(identifier: .gregorian)
        func date(_ day: Int, _ hour: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour)))
        }
        for zone in ["Europe/Vilnius", "America/Los_Angeles", "Pacific/Auckland"] {
            calendar.timeZone = try #require(TimeZone(identifier: zone))
            // The clocks change in this month.
            let breaks = BreakRules(numbers: try TrainingRules.test().numbers, dayCounter: CalendarDays(calendar: calendar))
            let last = WorkoutLog(
                position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: try date(24, 22), finishedAt: try date(24, 23),
                exercises: [])
            #expect(breaks.question(plan: try .sample(), history: [last], now: try date(30, 23)) == nil)
            #expect(breaks.question(plan: try .sample(), history: [last], now: try date(31, 1))?.days == 7)
        }
    }

    @Test func aBreakIsAskedAboutTwiceAtMost() async throws {
        let user = try await user()
        user.wait(8 * 86_400)
        await user.store.answer(try #require(question(user)), trained: false)
        #expect(question(user) == nil && loadReduction(user)?.reason == .weekOff)
        user.wait(7 * 86_400)
        await user.store.answer(try #require(question(user)), trained: false)
        user.wait(60 * 86_400)
        #expect(question(user) == nil && loadReduction(user)?.reason == .eightWeeksOff)
        let undo = try #require(workoutBuilder.breaks.undoable(plan: user.store.plan, history: user.store.workouts, now: user.date))
        await user.store.answer(undo, trained: true)
        #expect(loadReduction(user)?.reason == .forgotToLog && question(user) == nil)
    }

    @Test func forgottenWorkoutsCanBeAdded() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        _ = try await user.train()
        user.wait(12 * 86_400)
        await user.store.answer(try #require(question(user)), trained: true)
        #expect(loadReduction(user)?.loadShare == 1)
        #expect(await user.workoutCoordinator.logForgotten(try #require(user.store.progress.nextDay), on: user.date - 5 * 86_400))
        #expect(user.store.progress.nextDay?.id == 3 && loadReduction(user) == nil && question(user) == nil)
        #expect(try await repository.workouts() == user.store.workouts && user.store.workouts.count == 2)
    }

    @Test func twoWeeksAwayMeanOneEasyWorkoutAndThenTheOldWeights() async throws {
        let split = UserProfile(experience: .intermediate, daysPerWeek: 4)
        let user = try await user(split)
        user.wait(15 * 86_400)
        let back = try user.open()
        #expect(back.day.focus == .fullBody && Set(back.entries.map(\.exercise.muscle)) == Set(MuscleGroup.main))
        #expect(back.entries.allSatisfy { $0.planned.repsInReserve == 4 && $0.working.count == workoutBuilder.scheme.workingSets })
        _ = try await user.train()
        #expect(user.store.workouts.first?.wasEasy == true && loadReduction(user) == nil)
        #expect(try user.open().day.focus == user.store.progress.nextDay?.focus)
    }

    @Test func monthsAwayGrowBackWeekByWeek() async throws {
        let user = try await user()
        user.wait(70 * 86_400)
        var shares: [Double] = []
        while let loadReduction = loadReduction(user), loadReduction.isReturn, shares.count < 40 {
            shares.append(loadReduction.loadShare)
            _ = try await user.train()
        }
        // Ten weeks away, five weeks back.
        #expect(shares == shares.sorted() && shares.first == 0.7 && (10...13).contains(shares.count), "\(shares)")
        #expect(user.store.workouts.count == 4 + shares.count)
    }

    @Test func afterHalfAYearOldWeightsDoNotCount() async throws {
        let user = try await user(UserProfile(goal: .muscle, experience: .intermediate))
        user.wait(200 * 86_400)
        let first = try user.open()
        #expect(first.entries.allSatisfy { $0.last == nil && $0.working.count == workoutBuilder.scheme.workingSets })
        #expect(user.store.workouts.count == 4)
        _ = try await user.train()
        #expect(user.store.workouts.first?.wasEasy == false)
    }

    @Test func olderPeopleComeBackMoreGently() async throws {
        let user = try await user(UserProfile(age: 70))
        user.wait(10 * 86_400)
        #expect(loadReduction(user)?.reason == .weekOff)
        user.wait(5 * 86_400)
        #expect(loadReduction(user)?.reason == .fourWeeksOff)
    }

    @Test func aLighterWeekCanBeSkipped() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        for _ in 0..<15 { _ = try await user.train() }
        #expect(user.store.progress.currentWeek == 6 && loadReduction(user)?.reason == .lighterWeek)
        await user.store.setSkipsLighterWeek(true)
        #expect(loadReduction(user) == nil)
        let workout = try await user.train()
        #expect(
            workout.entries.allSatisfy { $0.working.count == workoutBuilder.scheme.workingSets }
                && user.store.workouts.first?.wasEasy == false)
    }

    @Test func theSameMusclesTomorrowGetAGentleHint() async throws {
        let user = try await TrainingScenario(
            repository: try SwiftDataTrainingRepository.inMemory(),
            plan: try .sample(UserProfile(experience: .intermediate, daysPerWeek: 4)))
        func advice(_ day: Int) throws -> RecoveryRules.Advice? {
            let days = user.store.plan.schedule.days
            return workoutBuilder.recovery.advice(
                for: try #require(days.first { $0.id == day }), others: days, history: user.store.workouts, now: user.date)
        }
        _ = try await user.train()
        user.wait(-2 * 86_400)
        #expect(try advice(2) == nil)
        #expect(try advice(3) == .instead(user.store.plan.schedule.days[1]))
        user.wait(86_400)
        #expect(try advice(3) == nil)
    }

    /// A year with random missed days. Nothing gets lost and no weight jumps after a break.
    @Test(arguments: [1, 2, 3])
    func aYearOfTrainingStaysCalm(seed: UInt64) async throws {
        var random = Seeded(state: seed)
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        var last: [String: Double] = [:]
        var workouts = 0
        let start = user.date
        while user.date < start + 365 * 86_400 {
            let gap = [1, 2, 2, 2, 3, 3, 5, 8, 15, 32].randomElement(using: &random) ?? 2
            user.wait(Double(gap) * 86_400)
            if user.store.progress.currentWeek == nil { await user.store.startNextBlock() }
            if let question = question(user) { await user.store.answer(question, trained: random.next() % 4 == 0) }
            let workout = try user.open()
            for entry in workout.entries {
                guard let weight = entry.middle?.weightKg else { continue }
                if let before = last[entry.id], before > 0 {
                    #expect(
                        weight <= max(before * 1.1, before + entry.steps.size(at: before) * 2) + 0.001, "\(entry.id) \(before) \(weight)")
                }
            }
            for (index, entry) in workout.entries.enumerated() {
                workout.show(index)
                while workout.currentSet != nil {
                    if workout.currentSet?.weightKg == nil, entry.exercise.usesWeight { for _ in 0..<4 { workout.changeWeight(up: true) } }
                    if random.next() % 3 == 0 { workout.changeCount(up: true) }
                    workout.completeSet()
                }
            }
            await workout.finish()
            workouts += 1
            if user.store.workouts.first?.wasEasy == false {
                for log in user.store.workouts.first?.exercises ?? [] { last[log.exerciseID] = log.sets.compactMap(\.weightKg).max() }
            }
        }
        #expect(user.store.workouts.count == workouts && workouts > 40)
        #expect(user.store.plan.block >= 3)
    }
}

private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
