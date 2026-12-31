import Foundation
import Observation

/// The offers of a new block. Only what the user accepts changes the plan.
@MainActor
@Observable
final class NewBlockViewModel {
    let offer: NewBlockOffer
    let catalog: ExerciseCatalog
    private(set) var isSaving = false
    /// Nil until the user chose.
    private(set) var levelAnswer: Bool?
    private(set) var exerciseAnswers: [Exercise.ID: Bool] = [:]
    var bodyWeightKg: Double
    private let store: TrainingStore

    init(offer: NewBlockOffer, store: TrainingStore, catalog: ExerciseCatalog) {
        self.offer = offer
        self.store = store
        self.catalog = catalog
        bodyWeightKg = store.plan.profile.weightKg
    }

    var nextBlock: Int { store.plan.block + 1 }

    var improvements: [WorkoutSummary.Improvement] {
        let results = BlockResults(block: store.plan.block, workouts: store.workouts, catalog: catalog)
        return Array(results.improvements.prefix(PlanConstants.numberOfImprovementsToShowAtNewBlock))
    }

    func answerLevel(_ accepts: Bool) { levelAnswer = accepts }
    func answer(_ exercise: Exercise.ID, accepts: Bool) { exerciseAnswers[exercise] = accepts }

    /// - Returns: true when the next block is saved.
    func start() async -> Bool {
        var answer = NewBlockAnswer(offer: offer)
        answer.acceptsLevel = levelAnswer == true
        answer.acceptedExercises = Set(exerciseAnswers.filter(\.value).keys)
        if bodyWeightKg != store.plan.profile.weightKg { answer.bodyWeightKg = bodyWeightKg }
        return await save(answer)
    }

    /// The block starts and nothing else changes.
    func skip() async -> Bool { await save(NewBlockAnswer(offer: offer)) }

    private func save(_ answer: NewBlockAnswer) async -> Bool {
        guard !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }
        return await store.startNextBlock(with: answer)
    }
}
