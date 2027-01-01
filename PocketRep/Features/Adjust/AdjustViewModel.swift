import Foundation
import Observation

@MainActor
@Observable
final class AdjustViewModel {
    private(set) var isSaving = false

    let catalog: ExerciseCatalog
    private let store: TrainingStore
    private let workoutBuilder: NextWorkoutBuilder
    private let editor: any TrainingPlanEditing
    private var advisor: AdjustmentBuilder { AdjustmentBuilder(editor: editor, workoutBuilder: workoutBuilder) }
    private let now: () -> Date

    init(store: TrainingStore, workoutBuilder: NextWorkoutBuilder, editor: any TrainingPlanEditing, now: @escaping () -> Date) {
        self.store = store
        self.now = now
        catalog = workoutBuilder.catalog
        self.workoutBuilder = workoutBuilder
        self.editor = editor
    }

    /// A finished block has no next workout to change.
    var hasNextWorkout: Bool { store.progress.nextDay != nil }

    var planned: [Exercise] {
        let ids = Set(store.plan.schedule.days.flatMap(\.exercises).map(\.exerciseID))
        return catalog.exercises.filter { ids.contains($0.id) }
    }

    var focusChoices: [MuscleGroup] { MuscleGroup.allCases.filter { $0 != store.plan.wishes.emphasis } }

    func alternatives(to id: Exercise.ID, hurts: Bool) -> [Exercise] {
        advisor.alternatives(to: id, hurts: hurts, plan: store.plan, history: store.workouts)
    }

    func result(for option: AdjustOption) -> AdjustResult {
        advisor.result(for: option, plan: store.plan, history: store.workouts, now: now())
    }

    /// - Returns: true when the plan shown in the preview is saved.
    func apply(_ option: AdjustOption, _ proposal: PlanProposal) async -> Bool {
        // The preview is worked out from the plan as it is now. If the plan changed since, nothing is saved.
        guard !isSaving, proposal.before == store.plan else { return false }
        isSaving = true
        defer { isSaving = false }
        guard await store.apply(proposal.after) else { return false }
        await store.note(.adjusted(option, .applied))
        return true
    }

    /// Remembers an answer that changed nothing.
    func leave(_ option: AdjustOption, _ outcome: TrainingEvent.Outcome) { Task { await store.note(.adjusted(option, outcome)) } }
}
