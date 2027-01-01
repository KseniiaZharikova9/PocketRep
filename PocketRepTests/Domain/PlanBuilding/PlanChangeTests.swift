import Foundation
import Testing
@testable import PocketRep

@MainActor
struct PlanChangeTests {
    private let rules: TrainingRules
    private let editor: TrainingPlanEditor
    init() throws {
        rules = try .test()
        editor = TrainingPlanEditor(rules: rules)
    }

    private func ids(_ plan: TrainingPlan) -> Set<Exercise.ID> { Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID)) }

    @Test func theSplitFitsTheNumberOfDays() throws {
        for days in PersonalDataLimits.trainingDaysPerWeek {
            for split in TrainingSplit.allCases {
                let profile = UserProfile(daysPerWeek: days, preferredSplit: split)
                #expect(TrainingSplit.choices(daysPerWeek: days).contains(profile.split))
                let focuses = try TrainingPlan.sample(profile).schedule.days.map(\.focus)
                #expect(focuses.count == days && (profile.split == .upperLower) == focuses.contains(.upperBody))
            }
        }
    }

    @Test func aNewSplitKeepsHistoryAndKnownExercisesAndCanBeUndone() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        _ = try await user.train()
        let before = user.store.plan
        let changed = try #require(user.store.preview([.days(4), .split(.upperLower)], on: user.date))
        #expect(user.store.plan == before)
        #expect(changed.block == before.block + 1 && changed.stage == before.stage)
        #expect(ids(changed).intersection(ids(before)).count >= ids(before).count / 2)
        #expect(await user.store.apply(changed))
        #expect(try await repository.load() == changed && user.store.workouts.count == 1)
        #expect(user.store.canUndoChange)
        #expect(await user.store.undoChange())
        #expect(user.store.plan == before)
        // After a workout with the new plan there is no way back.
        #expect(await user.store.apply(changed))
        user.wait(86_400)
        _ = try await user.train()
        #expect(!user.store.canUndoChange)
        #expect(await !user.store.undoChange())
    }

    @Test func wishesChangeOnlyWhatTheyName() throws {
        for days in 2...5 {
            let plan = try TrainingPlan.sample(UserProfile(goal: .muscle, experience: .intermediate, daysPerWeek: days))
            let out = try #require(plan.schedule.days.first?.exercises.first?.exerciseID)
            let without = try #require(editor.changing([.leaveOut(out)], in: plan, history: [], on: .now))
            #expect(!ids(without).contains(out) && without.block == plan.block)
            let with = try #require(editor.changing([.include("pec-deck")], in: plan, history: [], on: .now))
            #expect(ids(with).contains("pec-deck"))
            // The wish is kept in the next block.
            #expect(editor.startingNextBlock(with).wishes == with.wishes && ids(editor.startingNextBlock(with)) == ids(with))
            // Two long days have no time for another exercise, and they need all they have.
            guard days > 2 else {
                #expect(
                    editor.changing([.emphasize(.back)], in: plan, history: [], on: .now)?.schedule.weeklySets(
                        for: .back, in: rules.catalog) ?? 0 <= plan.schedule.weeklySets(for: .back, in: rules.catalog))
                continue
            }
            let muscle = try #require(editor.changing([.emphasize(.back)], in: plan, history: [], on: .now))
            #expect(muscle.schedule.weeklySets(for: .back, in: rules.catalog) > plan.schedule.weeklySets(for: .back, in: rules.catalog))
            #expect(muscle.schedule.weeklySets(for: .chest, in: rules.catalog) == plan.schedule.weeklySets(for: .chest, in: rules.catalog))
        }
    }

    /// What a long day left out does not come back when it loads an area that hurts.
    @Test func anExerciseLeftOutForTimeFollowsAProtectedArea() throws {
        for area in Limitation.allCases {
            for days in UserProfile.daysChoices {
                let plan = try TrainingPlan.sample(UserProfile(goal: .strength, experience: .advanced, daysPerWeek: days))
                guard let changed = editor.changing([.hurts(area)], in: plan, history: [], on: .now) else { continue }
                for item in changed.schedule.days.flatMap({ $0.exercises + ($0.leftOutForTime ?? []) }) {
                    #expect(rules.catalog[item.exerciseID]?.avoidFor.contains(area) == false, "\(item.exerciseID)")
                }
            }
        }
    }

    @Test func wishesNeverOverrideAProtectedArea() throws {
        let plan = try TrainingPlan.sample(UserProfile(limitations: [.knee]))
        #expect(editor.changing([.include("leg-extension")], in: plan, history: [], on: .now).map(ids)?.contains("leg-extension") != true)
        let everyLegExercise = rules.catalog.exercises.filter { $0.muscle == .quads }.map { PlanChange.leaveOut($0.id) }
        let without = editor.changing(everyLegExercise, in: plan, history: [], on: .now) ?? plan
        #expect(without.schedule.weeklyWorkouts(for: .quads, in: rules.catalog) >= 2)
    }

    @Test func repeatingAChangeAddsNothing() throws {
        let once = try #require(
            editor.changing([.emphasize(.back)], in: try .sample(UserProfile(experience: .intermediate)), history: [], on: .now))
        #expect(editor.changing([.emphasize(.back)], in: once, history: [], on: .now) == nil)
    }

    @Test func beginnersDoNotGetMoreSetsByChangingThePlan() throws {
        var plan = try TrainingPlan.sample(UserProfile(goal: .muscle))
        for days in [4, 3, 5, 2, 4] { plan = try #require(editor.changing([.days(days)], in: plan, history: [], on: .now)) }
        #expect(plan.block == 6 && plan.schedule.days.flatMap(\.exercises).allSatisfy { $0.sets == 3 })
        #expect(plan.changes.count == 5 && plan.changes.dropFirst().allSatisfy { $0.before == nil })
    }

    @Test func settingsShowTheResultFirst() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let model = PlanSettingsViewModel(store: user.store, catalog: rules.catalog, now: { .now })
        #expect(model.changes.isEmpty && model.preview == nil)
        #expect(await !model.apply())
        model.profile.daysPerWeek = 4
        #expect(model.changes == [.days(4), .split(.upperLower)])
        #expect(user.store.plan.schedule.days.count == 3)
        #expect(await model.apply())
        #expect(user.store.plan.schedule.days.count == 4 && model.changes.isEmpty)
    }

    /// The days of the week and the plan never say different things.
    @Test func thePlanFollowsTheChosenDays() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let reminders = ReminderService(
            store: ForgettingReminderStore(), alerts: ReminderAlerts(logger: .test), language: LanguageService.test())
        func settings() -> PlanSettingsViewModel {
            PlanSettingsViewModel(store: user.store, catalog: rules.catalog, reminders: reminders, now: { .now })
        }
        let first = settings()
        #expect(first.trainingDays.isEmpty && first.workoutsWithoutDays == 3 && !first.canApply)
        first.toggle(.monday)
        #expect(first.trainingDays.trainingDaysProblem == .tooFew && first.changes.isEmpty && !first.canApply)
        for day in [Weekday.wednesday, .friday] { first.toggle(day) }
        // The same number of workouts, so only the days are saved.
        #expect(first.changes.isEmpty && first.canApply)
        #expect(await first.apply())
        #expect(reminders.settings.days == [.monday, .wednesday, .friday])
        let second = settings()
        #expect(second.trainingDays == reminders.settings.days && second.workoutsWithoutDays == nil)
        second.toggle(.saturday)
        #expect(second.changes == [.days(4), .split(.upperLower)])
        #expect(await second.apply())
        #expect(user.store.plan.schedule.days.count == 4 && reminders.settings.days.count == 4)
    }
}
