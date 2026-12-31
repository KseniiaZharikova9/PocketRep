import Foundation
import SwiftData
import Testing
@testable import PocketRep

/// A plan is set aside instead of deleted.
@MainActor
struct PreviousPlanTests {
    private struct Row: Equatable { let reason: String, isOffered: Bool, payload: Data }

    private let container: ModelContainer
    private let repository: SwiftDataTrainingRepository

    init() throws {
        container = try .training(ModelConfiguration(isStoredInMemoryOnly: true))
        repository = SwiftDataTrainingRepository(modelContainer: container)
    }

    private func rows(_ container: ModelContainer? = nil) throws -> [Row] {
        try ModelContext(container ?? self.container).fetch(FetchDescriptor<StoredEarlierPlan>(sortBy: [SortDescriptor(\.date)]))
            .map { Row(reason: $0.reason, isOffered: $0.isOffered, payload: $0.payload) }
    }

    private func appModel(_ repository: SwiftDataTrainingRepository? = nil) throws -> AppCoordinator {
        let repository = repository ?? self.repository, editor = TrainingPlanEditor(rules: try .test())
        return AppCoordinator(openStore: { repository }, canRun: { editor.canRun($0, history: $1) }, logger: .test)
    }

    private func plan(days: Int) throws -> TrainingPlan { try .sample(UserProfile(daysPerWeek: days)) }

    private func current(_ model: AppCoordinator) throws -> TrainingPlan {
        guard case .ready(let plan) = model.phase else { throw FakeError() }
        return plan
    }

    // MARK: Start over and bring back

    @Test func startingOverCanBeUndoneFromTheFirstScreen() async throws {
        let old = try plan(days: 3)
        try await repository.save(old)
        let model = try appModel()
        await model.start()
        await model.startOver()
        #expect(model.phase == .onboarding && model.canBringBack)
        #expect(try await repository.load() == nil)
        // Also after the app was closed.
        let next = try appModel()
        await next.start()
        #expect(next.phase == .onboarding && next.canBringBack)
        await next.bringBack()
        #expect(try current(next) == old)
        #expect(try await repository.load() == old)
        #expect(try rows().isEmpty)
    }

    @Test func thePlansChangePlacesAndTheHistoryStays() async throws {
        let user = try await TrainingScenario(repository: repository, plan: try plan(days: 3))
        try await repository.save(user.store.plan)
        _ = try await user.train()
        let old = try #require(try await repository.load()), history = try await repository.workouts()
        #expect(!history.isEmpty)

        let model = try appModel()
        await model.start()
        await model.startOver()
        await model.accept(try plan(days: 2))
        let new = try current(model)
        for _ in 1...2 {
            #expect(try await TrainingScenario(repository: repository, plan: try current(model)).store.canBringBackPreviousPlan)
            await model.bringBack()
            #expect(try current(model) == old)
            #expect(try await TrainingScenario(repository: repository, plan: old).store.canBringBackPreviousPlan)
            await model.bringBack()
            #expect(try current(model) == new)
        }
        #expect(try await repository.workouts() == history)
        #expect(try rows().count == 1)
    }

    @Test func onlyTheLastPlanIsKept() async throws {
        for days in 2...4 {
            try await repository.save(try plan(days: days))
            try await repository.startOver()
        }
        #expect(try rows().count == 1)
        #expect(try await repository.loadPreviousPlan() == (try plan(days: 4)))
    }

    /// The offer ends with the first workout, whether it was done now or logged later, and does not come back.
    @Test(arguments: [false, true])
    func theOfferEndsWithTheFirstWorkout(isLoggedLater: Bool) async throws {
        try await repository.save(try plan(days: 3))
        try await repository.startOver()
        let new = try plan(days: 2)
        try await repository.save(new)
        let user = try await TrainingScenario(repository: repository, plan: new)
        #expect(user.store.canBringBackPreviousPlan)
        let workout = try user.open()
        #expect(user.store.draft == nil || !user.store.canBringBackPreviousPlan)
        if isLoggedLater {
            #expect(await workout.discard())
            user.workoutCoordinator.active = nil
            #expect(user.store.canBringBackPreviousPlan)
            #expect(await user.workoutCoordinator.logForgotten(try #require(user.store.progress.nextDay), on: user.date))
        } else {
            _ = try await user.train()
        }
        #expect(!user.store.canBringBackPreviousPlan)
        #expect(try await repository.loadPreviousPlan() == nil)
        #expect(!(try await TrainingScenario(repository: repository, plan: new)).store.canBringBackPreviousPlan)
        for done in try await repository.workouts() { try await repository.delete(done.id) }
        #expect(try await repository.loadPreviousPlan() == nil)
        await #expect(throws: (any Error).self) { try await repository.bringBackPreviousPlan() }
        #expect(try await repository.load()?.schedule == new.schedule)
        // It is still kept, only no longer offered.
        #expect(try rows().map(\.isOffered) == [false])
    }

    @Test func changesOfThePlanKeepTheOffer() async throws {
        try await repository.save(try plan(days: 3))
        try await repository.startOver()
        try await repository.save(try plan(days: 2))
        try await repository.save(try plan(days: 4))
        #expect(try await repository.loadPreviousPlan() == (try plan(days: 3)))
    }

    // MARK: Unreadable plans

    @Test func aPlanThatCannotBeReadIsKeptAsItIs() async throws {
        let broken = [Data(#"{"plan":"from another version"}"#.utf8), Data([0, 1, 2, 255])]
        for payload in broken {
            let context = ModelContext(container)
            try context.delete(model: StoredProgram.self)
            context.insert(StoredProgram(createdAt: .now, payload: payload))
            try context.save()
            let model = try appModel()
            await model.start()
            #expect(model.phase == .onboarding && model.error == .savedPlanUnreadable && !model.canBringBack)
            await model.accept(try plan(days: 3))
            #expect(try await repository.load()?.schedule == (try plan(days: 3)).schedule)
        }
        // Starting over again and again does not touch them.
        for _ in 1...3 {
            try await repository.startOver()
            try await repository.save(try plan(days: 2))
        }
        let kept = try rows().filter { $0.reason == SetAsideReason.unreadable.rawValue }
        #expect(kept.map(\.payload) == broken && kept.allSatisfy { !$0.isOffered })
    }

    // MARK: Plans the app makes again

    @Test func aRebuiltPlanKeepsTheOneBeforeButDoesNotOfferIt() async throws {
        let sample = try plan(days: 3)
        var days = sample.schedule.days
        let retired = PlannedExercise(exerciseID: "sit-to-stand", sets: 2, target: 8...12, restSeconds: 60, repsInReserve: 3)
        days[0] = TrainingDay(id: days[0].id, focus: days[0].focus, exercises: [retired] + days[0].exercises.dropFirst())
        let old = TrainingPlan(profile: sample.profile, schedule: WeekSchedule(days: days))
        try await repository.save(old)
        let user = try await TrainingScenario(repository: repository, plan: old)
        #expect(user.store.plan != old && !user.store.canBringBackPreviousPlan)
        let row = try #require(try rows().first)
        #expect(row.reason == SetAsideReason.rebuilt.rawValue && !row.isOffered)
        #expect(try JSONDecoder().decode(TrainingPlan.self, from: row.payload) == old)

        // The same plan, set aside by the user before an update, is not offered either.
        try await repository.save(old)
        try await repository.startOver()
        let model = try appModel()
        await model.start()
        #expect(model.phase == .onboarding && !model.canBringBack)
        #expect(try rows().count == 2)
    }

    @Test func aPlanForAProtectedAreaOrAHeavyBarIsNotOffered() throws {
        let editor = TrainingPlanEditor(rules: try .test()), catalog = try ExerciseCatalog.test()
        for days in 2...5 { #expect(editor.canRun(try self.plan(days: days), history: [])) }
        func plan(containing exercise: Exercise, _ profile: UserProfile) throws -> TrainingPlan {
            var schedule = try TrainingPlan.sample(profile).schedule.days
            let item = PlannedExercise(exerciseID: exercise.id, sets: 2, target: 8...12, restSeconds: 60, repsInReserve: 3)
            schedule[0] = TrainingDay(id: schedule[0].id, focus: schedule[0].focus, exercises: [item] + schedule[0].exercises.dropFirst())
            return TrainingPlan(profile: profile, schedule: WeekSchedule(days: schedule))
        }
        let knees = try #require(catalog.exercises.first { $0.avoidFor.contains(.knee) })
        #expect(!editor.canRun(try plan(containing: knees, UserProfile(limitations: [.knee])), history: []))
        let light = UserProfile(weightKg: 45, sex: .female)
        let selector = try TrainingRules.test().selector
        let bar = try #require(catalog.exercises.first { selector.isBarTooHeavy($0, for: light) })
        #expect(!editor.canRun(try plan(containing: bar, light), history: []))
    }

    // MARK: Databases of earlier versions

    /// The version before this one, with the current format and with the oldest one, which had only a profile and a plan.
    @Test(arguments: [false, true])
    func theVersionBeforeOpensWithNothingLost(isOldestFormat: Bool) async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let configuration = ModelConfiguration(url: folder.appending(path: "old.store"))
        var plan = try plan(days: 3)
        // The oldest one says nothing about the rules for the sets.
        if isOldestFormat { plan.setRules = nil }
        var payload = try JSONEncoder().encode(plan)
        if isOldestFormat {
            let all = try #require(try JSONSerialization.jsonObject(with: payload) as? [String: Any])
            payload = try JSONSerialization.data(withJSONObject: all.filter { ["profile", "plan"].contains($0.key) })
        }
        let done = WorkoutLog(
            position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: Date(timeIntervalSince1970: 1),
            finishedAt: Date(timeIntervalSince1970: 2), exercises: [])
        do {
            let context = ModelContext(
                try ModelContainer(for: Schema(versionedSchema: TrainingSchemaV4.self), configurations: configuration))
            context.insert(StoredProgram(createdAt: .now, payload: payload))
            context.insert(StoredWorkout(finishedAt: done.finishedAt, dayID: 1, payload: try JSONEncoder().encode(done)))
            context.insert(StoredEvent(date: .now, payload: try JSONEncoder().encode(TrainingEvent(date: .now, kind: .blockStarted(2)))))
            try context.save()
        }
        let container = try ModelContainer.training(configuration), repository = SwiftDataTrainingRepository(modelContainer: container)
        #expect(try await repository.load() == plan)
        #expect(try await repository.workouts() == [done])
        #expect(try await repository.events().map(\.kind) == [.blockStarted(2)])
        #expect(try await repository.loadPreviousPlan() == nil)
        try await repository.startOver()
        #expect(try rows(container).map(\.payload) == [payload])
        #expect(try await repository.bringBackPreviousPlan() == plan)
        #expect(try await repository.load() == plan)
    }
}
