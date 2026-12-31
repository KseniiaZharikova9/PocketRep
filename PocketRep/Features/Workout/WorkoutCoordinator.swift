import Foundation
import Observation

/// Opens workouts for every screen, so there is never more than one in progress.
@MainActor
@Observable
final class WorkoutCoordinator {
    enum Action: Equatable {
        case start, resume
        /// Another workout has to be finished or discarded first.
        case blocked
    }

    /// The sheets over the open workout.
    enum Sheet: Identifiable {
        case exercises, swapExercise, addExercise
        var id: Self { self }
    }

    var active: WorkoutViewModel?
    var sheet: Sheet?

    private let store: TrainingStore
    private let workoutBuilder: NextWorkoutBuilder
    private let alerts: any RestNotifying
    let now: () -> Date

    init(store: TrainingStore, workoutBuilder: NextWorkoutBuilder, alerts: any RestNotifying, now: @escaping () -> Date = { .now }) {
        self.store = store
        self.workoutBuilder = workoutBuilder
        self.alerts = alerts
        self.now = now
    }

    func present(_ sheet: Sheet) { self.sheet = sheet }

    func action(for day: TrainingDay) -> Action {
        guard let draft = store.draft else { return .start }
        return draft.position == position(for: day) ? .resume : .blocked
    }

    func open(_ day: TrainingDay) {
        switch action(for: day) {
        case .start: show(newDraft(for: day))
        case .resume: resume()
        case .blocked: break
        }
    }

    func resume() {
        guard let draft = store.draft else { return }
        show(draft)
    }

    /// An alert that is already waiting has to speak the new language.
    func languageChanged() {
        guard let draft = store.draft, let end = draft.restEndsAt, end > now(), draft.entries.indices.contains(draft.index),
            let exercise = workoutBuilder.catalog[draft.entries[draft.index].exerciseID]
        else { return }
        alerts.schedule(at: end, exercise: exercise.name)
    }

    private func position(for day: TrainingDay) -> WorkoutPosition {
        WorkoutPosition(block: store.plan.block, week: store.progress.currentWeek ?? PlanConstants.weeksInTrainingBlock, day: day.id)
    }

    /// A workout that was done but not logged, with every set as planned.
    func logForgotten(_ day: TrainingDay, on date: Date, repsInReserveAnswer: RepsInReserveAnswer? = nil) async -> Bool {
        var draft = newDraft(for: day)
        draft.markAllDone()
        for entry in draft.entries.indices where draft.entries[entry].load?.rules.entry != LoadRules.Entry.none {
            draft.entries[entry].repsInReserveAnswer = repsInReserveAnswer
        }
        return await store.add(draft, finishedAt: date)
    }

    private func newDraft(for day: TrainingDay) -> WorkoutDraft {
        workoutBuilder.draft(
            for: day, position: position(for: day), plan: store.plan, history: store.workouts, personal: store.predictions, now: now())
    }

    private func show(_ draft: WorkoutDraft) {
        active = WorkoutViewModel(
            draft: draft, day: draft.day(in: store.plan.schedule), store: store, workoutBuilder: workoutBuilder, alerts: alerts, now: now)
    }
}
