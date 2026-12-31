import Foundation
import Testing
@testable import PocketRep

/// The treadmill walk before and after the exercises.
@MainActor
struct WalkRulesTests {
    private let workoutBuilder: NextWorkoutBuilder
    private let rules: WalkRules

    init() throws {
        workoutBuilder = try .test()
        rules = try #require(try TrainingRules.test().walks)
    }

    private func short(_ day: TrainingDay, _ plan: TrainingPlan, _ minutes: Int) -> TrainingDay {
        workoutBuilder.workout(day, plan: plan, loadReduction: LoadReduction(reason: .shorter, maxMinutes: minutes))
    }

    @Test func everyWorkoutHasBothWalksAndTheTimeCountsThem() throws {
        let plan = try TrainingPlan.sample()
        let usual = rules.usual(for: plan.profile)
        #expect(usual == Walks(before: Walk(minutes: 10, speedKmh: 4.5), after: Walk(minutes: 10, speedKmh: 4)))
        for day in plan.schedule.days {
            #expect(day.walks == nil)
            for loadReduction in [nil, LoadReduction(reason: .lighterWeek), LoadReduction(reason: .sore, area: .legs)] {
                let workout = workoutBuilder.workout(day, plan: plan, loadReduction: loadReduction)
                #expect(workout.walks == usual)
                #expect(
                    workout.estimatedMinutes == TrainingDay(id: 1, focus: .fullBody, exercises: workout.exercises).estimatedMinutes + 20)
            }
        }
    }

    @Test func theSpeedFollowsLevelAndAge() {
        func speeds(_ experience: Experience, _ age: Int) -> [Double?] {
            let walks = rules.usual(for: UserProfile(age: age, experience: experience))
            return [walks.before?.speedKmh, walks.after?.speedKmh]
        }
        #expect(speeds(.beginner, 30) == [4.5, 4] && speeds(.intermediate, 64) == [5, 4] && speeds(.advanced, 30) == [5.5, 4.5])
        for experience in Experience.allCases { #expect(speeds(experience, 65) == [4, 3.5]) }
    }

    /// The limit always holds. The walks give way before any exercise or set does.
    @Test func aShortWorkoutShortensTheWalksFirst() throws {
        var seen: Set<Int> = []
        for days in 2...5 {
            for experience in Experience.allCases {
                let plan = try TrainingPlan.sample(UserProfile(experience: experience, daysPerWeek: days))
                for day in plan.schedule.days {
                    let full = workoutBuilder.workout(day, plan: plan, loadReduction: nil)
                    for minutes in [20, 30, 45] + [full.estimatedMinutes, full.estimatedMinutes - 4, full.estimatedMinutes - 12] {
                        let workout = short(day, plan, minutes), walks = try #require(workout.walks)
                        #expect(workout.fits(minutes: minutes) && workout.estimatedMinutes <= minutes)
                        #expect(walks.before.map { [5, 10].contains($0.minutes) } == true)
                        if walks.after != nil { #expect(workout.exercises == day.exercises) }
                        if workout.exercises != day.exercises { #expect(walks.minutes == 5 && walks.after == nil) }
                        seen.insert(walks.minutes)
                    }
                }
            }
        }
        #expect(seen == [5, 15, 20])
    }

    @Test func theWalksAreDoneOrSkippedAndKeptInTheRecord() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        let workout = try user.open()
        #expect(workout.walk?.place == .before && workout.isUntouched)
        workout.startWalk()
        #expect(workout.walk?.endsAt == user.date.addingTimeInterval(600) && !workout.isUntouched)
        // The timer goes on after the app was closed.
        let saved = try await {
            await user.store.finishSaving(); return try await repository.loadDraft()
        }()
        #expect(saved?.openWalk?.startedAt == user.date)
        user.wait(600)
        workout.endWalk(.done)
        #expect(workout.walk == nil)
        repeat {
            while workout.currentSet != nil { workout.completeSet() }
            workout.goToNext()
        } while workout.openSetCount > 0
        #expect(workout.walk?.place == .after)
        workout.endWalk(.skipped)
        #expect(workout.walk == nil)
        await workout.finish()
        #expect(workout.summary?.walks.map(\.outcome) == [.done, .skipped])
        let record = try #require(try await repository.workouts().first?.record)
        #expect(record.walks?.map(\.place) == [.before, .after] && record.walks?.first?.endedAt != nil)
    }

    @Test func aWalkWithoutAnAnswerCountsAsSkippedAndAForgottenWorkoutSaysNothing() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.open()
        for _ in 0..<2 { workout.completeSet() }
        #expect(workout.walk == nil)
        await workout.finish()
        #expect(user.store.workouts.first?.record?.walks?.map(\.outcome) == [.skipped, .skipped])
        user.wait(200_000)
        #expect(await user.workoutCoordinator.logForgotten(try #require(user.store.progress.nextDay), on: user.date))
        #expect(user.store.workouts.first?.record?.walks == nil)
    }

    /// A workout opened by the version before has no walk and goes on as it was.
    @Test func anOldDraftHasNoWalk() throws {
        let old =
            #"{"slot":{"block":1,"week":1,"day":2},"startedAt":100,"index":0,"entries":[{"exerciseID":"leg-press","sets":[{"id":1,"count":8,"isDone":false}]}]}"#
        let draft = try JSONDecoder().decode(WorkoutDraft.self, from: Data(old.utf8))
        #expect(draft.openWalk == nil && draft.day(in: WeekSchedule(days: [])).walks == nil)
    }

    @Test(arguments: AppLanguage.allCases)
    func theLinesNameTheTimeAndTheSpeed(language: AppLanguage) throws {
        let text = CatalogText.app(language), walk = Walk(minutes: 10, speedKmh: 5)
        let minutes = Units.minutes(walk.minutes, locale: text.locale), speed = Units.speed(walk.speedKmh, locale: text.locale)
        let before = try text(Walks.Place.before.line(minutes: minutes, speed: speed)),
            after = try text(Walks.Place.after.line(minutes: minutes, speed: speed))
        #expect(
            try before == text(.walkBeforeLine(minutes: minutes, speed: speed))
                && after == text(.walkAfterLine(minutes: minutes, speed: speed)))
        #expect(before != after && [before, after].allSatisfy { $0.contains(minutes) && $0.contains(speed) })
        #expect(minutes.contains(text.symbol(UnitDuration.minutes)))
        // One decimal, also when it is zero.
        #expect(speed.contains(walk.speedKmh.formatted(.number.precision(.fractionLength(1)).locale(text.locale))))
    }
}
