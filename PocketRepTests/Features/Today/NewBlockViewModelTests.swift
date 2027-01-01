import Foundation
import Testing
@testable import PocketRep

@MainActor
struct NewBlockViewModelTests {
    private let rules: TrainingRules
    private let user: TrainingScenario

    /// The first block is done.
    init() async throws {
        rules = try .test()
        user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        while user.store.progress.currentWeek != nil { try await user.train(spare: .two) }
    }

    private func offer() throws -> (NewBlockOffer, id: Exercise.ID) {
        let id = try #require(user.store.plan.schedule.days.first?.exercises.map(\.exerciseID).first { rules.catalog[$0]?.load == .stack })
        return (.changes([.init(exercise: id, change: .lighterStart(id, weightKg: 5), reason: .standstill(weeks: 8))]), id)
    }

    private func model(_ offer: NewBlockOffer) -> NewBlockViewModel {
        NewBlockViewModel(offer: offer, store: user.store, catalog: rules.catalog)
    }

    @Test func oneTapSkipsEverything() async throws {
        let (offer, id) = try offer(), model = model(offer), before = user.store.plan
        model.answer(id, accepts: true)
        #expect(await model.skip())
        #expect(user.store.plan.block == before.block + 1 && user.store.plan.changes == before.changes)
        #expect(user.store.plan.blockAnswers.lighterStarts.isEmpty && user.store.plan.blockAnswers.last(for: id) { $0 == .declined } != nil)
        #expect(!(await model.skip()))
    }

    @Test func anAcceptedChangeIsSavedAndCanBeUndone() async throws {
        let (offer, id) = try offer(), model = model(offer)
        #expect(!model.improvements.isEmpty && model.improvements.count <= 3)
        model.answer(id, accepts: false)
        model.answer(id, accepts: true)
        model.bodyWeightKg = 72
        #expect(await model.start())
        let plan = user.store.plan
        #expect(plan.block == 2 && plan.blockAnswers.lighterStarts[id]?.weightKg == 5 && plan.profile.weightKg == 72)
        #expect(user.store.canUndoChange)
        #expect(await user.store.undoChange())
        // The weight is a fact, not a change of the training.
        #expect(user.store.plan.blockAnswers.lighterStarts.isEmpty && user.store.plan.block == 2 && user.store.plan.profile.weightKg == 72)
    }

    @Test func noAnswerChangesNothing() async throws {
        let level = model(.level(.init(next: .intermediate, months: 3)))
        #expect(level.levelAnswer == nil)
        #expect(await level.start())
        #expect(user.store.plan.profile.experience == .beginner && user.store.plan.blockAnswers.levelDeclined == .init(stage: 2, times: 1))
    }

    @Test func theLastPlateLowersTheSetsToCome() async throws {
        await user.store.startNextBlock()
        let workout = try user.open()
        let index = try #require(workout.entries.firstIndex { $0.exercise.load == .stack })
        workout.show(index)
        let weight = try #require(workout.weightOnTheMachine)
        await workout.setHeaviest(weight)
        let entry = try #require(workout.current)
        #expect(entry.steps.heaviest == weight && entry.sets.allSatisfy { ($0.weightKg ?? 0) <= weight })
        await workout.setHeaviest(nil)
        #expect(workout.current?.steps.heaviest == nil)
    }

    @Test func ageAndWeightCanBeCorrectedAtAnyTime() async throws {
        let settings = PlanSettingsViewModel(store: user.store, catalog: rules.catalog, now: { [user] in user.date })
        let block = user.store.plan.block, age = user.store.plan.profile.age
        #expect(settings.changes.isEmpty && settings.age == age && UserProfile.ageChoices.contains(age))
        settings.age += 1
        settings.profile.weightKg += 5
        #expect(settings.changes == [.age(age + 1), .bodyWeight(settings.profile.weightKg)])
        #expect(await settings.apply())
        #expect(user.store.plan.profile.age == age + 1 && user.store.plan.block == block && settings.changes.isEmpty)
        #expect(user.store.plan.profile.weightCheckedAt == user.date && user.store.plan.profile.ageCheckedAt == user.date)
    }
}
