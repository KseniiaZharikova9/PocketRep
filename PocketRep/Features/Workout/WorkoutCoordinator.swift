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
    private let sound: (any RestSoundPlaying)?
    private let activity: (any WorkoutActivityPresenting)?
    let now: () -> Date

    init(
        store: TrainingStore, workoutBuilder: NextWorkoutBuilder, alerts: any RestNotifying, sound: (any RestSoundPlaying)? = nil,
        activity: (any WorkoutActivityPresenting)? = nil, now: @escaping () -> Date = { .now }
    ) {
        self.store = store
        self.workoutBuilder = workoutBuilder
        self.alerts = alerts
        self.sound = sound
        self.activity = activity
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
        if let active, active.summary == nil { activity?.update(active) }
        guard let draft = store.draft, let end = draft.restEndsAt, end > now(), draft.entries.indices.contains(draft.index),
            let exercise = workoutBuilder.catalog[draft.entries[draft.index].exerciseID]
        else { return }
        alerts.schedule(at: end, exercise: exercise.name)
    }

    /// Takes a workout off the Lock Screen that is no longer open, such as after a crash.
    func removeLeftoverActivity() { if store.isLoaded, store.draft == nil, active == nil { activity?.end() } }

    /// The workout in progress was deleted together with its plan. Nothing outside of the app may still speak of it.
    func forgetWorkout() {
        active = nil
        alerts.cancel()
        activity?.end()
    }

    /// Does what a button outside of the app asks for, and returns when it is saved and shown.
    func perform(_ command: WorkoutCommand, stepID: String) async {
        if active == nil { resume() }
        guard let active, active.summary == nil else { return removeLeftoverActivity() }
        await active.perform(command, stepID: stepID, locale: activity?.locale ?? .current)
        await store.finishSaving()
        await activity?.finishUpdating()
        await alerts.finishUpdating()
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
            draft: draft, day: draft.day(in: store.plan.schedule), store: store, workoutBuilder: workoutBuilder, alerts: alerts,
            sound: sound, activity: activity, now: now)
    }
}
