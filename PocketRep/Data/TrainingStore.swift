import Foundation
import Observation

/// The plan with everything done so far. Screens read it, so they all change together.
@MainActor
@Observable
final class TrainingStore {
    private(set) var plan: TrainingPlan
    /// Newest first.
    private(set) var workouts: [WorkoutLog] = []
    private(set) var draft: WorkoutDraft?
    /// The plan before this one, as long as it can be brought back.
    private var previousPlan: TrainingPlan?
    private(set) var isLoaded = false
    /// What the small model says about the next weights. Worked out again after every change.
    private(set) var predictions = PersonalPredictions.none
    var error: TrainingStoreError?

    private let repository: any TrainingRepository
    private let editor: any TrainingPlanEditing
    private let logger: any AppLogger
    private let now: () -> Date
    private let predict: Predict
    private var prediction: Task<Void, Never>?
    private var pendingSave: Task<Void, Never>?
    private var loading: Task<Void, Never>?

    typealias Predict = @Sendable (TrainingPlan, [WorkoutLog], Date) async -> PersonalPredictions

    init(
        plan: TrainingPlan, repository: any TrainingRepository, editor: any TrainingPlanEditing, logger: any AppLogger,
        now: @escaping () -> Date = { .now },
        predict: @escaping Predict = { _, _, _ in .none }
    ) {
        self.plan = plan
        self.repository = repository
        self.editor = editor
        self.logger = logger
        self.now = now
        self.predict = predict
    }

    var progress: BlockProgress { BlockProgress(plan: plan, workouts: workouts) }

    /// A screen and a button on the Lock Screen can ask at the same time. Reading twice could bring back an older workout.
    func load() async {
        if loading == nil { loading = Task { await read() } }
        await loading?.value
    }

    private func read() async {
        do {
            workouts = try await repository.workouts()
            draft = try await repository.loadDraft().map(withPlannedExercises)
            previousPlan = try await repository.loadPreviousPlan()
            let schedule = plan.schedule
            await updatePlan()
            // From now on the open workout must not depend on the plan it was started with.
            if let draft, schedule != plan.schedule { record(draft) }
        } catch {
            report(.unreadable, cause: error)
        }
        refreshPredictions()
        isLoaded = true
    }

    /// The model reads the whole log, so it runs away from the main actor. Until it is done, the rules decide alone.
    func refreshPredictions() {
        prediction?.cancel()
        prediction = Task {
            let result = await predict(plan, workouts, now())
            if !Task.isCancelled { predictions = result }
        }
    }

    func finishPredicting() async { await prediction?.value }

    private func forgetPredictions() {
        predictions = predictions.withoutAnswers
        refreshPredictions()
    }

    /// Drafts from earlier versions rely on the plan, which can change from now on.
    private func withPlannedExercises(_ draft: WorkoutDraft) -> WorkoutDraft {
        var draft = draft
        let items = plan.schedule.days.first { $0.id == draft.position.day }?.exercises ?? []
        for index in draft.entries.indices where draft.entries[index].planned == nil {
            draft.entries[index].planned = items.first { $0.exerciseID == draft.entries[index].exerciseID }
        }
        return draft
    }

    /// The safer plan is used even if saving it fails. It is then worked out again next time.
    private func updatePlan() async {
        let done = workouts.flatMap(\.exercises).map(\.exerciseID) + (draft?.entries.map(\.exerciseID) ?? [])
        let updated = editor.updated(plan, keeping: Set(done))
        guard updated != plan else { return }
        plan = updated
        do {
            try await repository.saveRebuilt(updated)
        } catch {
            logger.report(.updatedPlanNotSaved, cause: error)
        }
    }

    // MARK: Workout in progress

    /// Saves in the order of the changes, without making the screen wait.
    func record(_ draft: WorkoutDraft) {
        if self.draft == nil { logger.record(.workoutStarted) }
        self.draft = draft
        let previous = pendingSave
        pendingSave = Task {
            await previous?.value
            do {
                try await repository.save(draft)
            } catch {
                report(.notSaved, cause: error)
            }
        }
    }

    func finishSaving() async { await pendingSave?.value }

    /// Returns nil, and keeps the workout open, when it could not be saved.
    func finish(_ draft: WorkoutDraft, at date: Date) async -> WorkoutLog? {
        await finishSaving()
        let workout = draft.log(finishedAt: date)
        do {
            try await repository.finish(workout)
            workouts.insert(workout, at: 0)
            previousPlan = nil
            self.draft = nil
            forgetPredictions()
            logger.record(.workoutFinished)
            return workout
        } catch {
            report(.notSaved, cause: error)
            return nil
        }
    }

    func discardDraft() async -> Bool {
        await finishSaving()
        let position = draft?.position
        let isDiscarded = await attempt(.notDeleted) {
            try await repository.discardDraft()
            draft = nil
        }
        if isDiscarded, let position { await note(.workoutDiscarded(position)) }
        return isDiscarded
    }

    // MARK: History and blocks

    @discardableResult
    func update(_ workout: WorkoutLog) async -> Bool {
        await attempt(.notSaved) {
            try await repository.update(workout)
            if let index = workouts.firstIndex(where: { $0.id == workout.id }) { workouts[index] = workout }
            forgetPredictions()
        }
    }

    /// Saves the numbers the user corrected, and notes that they were corrected.
    func correct(_ workout: WorkoutLog) async -> Bool {
        guard await update(workout.corrected(at: now())) else { return false }
        logger.record(.workoutCorrected)
        return true
    }

    func delete(_ id: WorkoutLog.ID) async -> Bool {
        let isDeleted = await attempt(.notDeleted) {
            try await repository.delete(id)
            workouts.removeAll { $0.id == id }
            forgetPredictions()
        }
        if isDeleted { await note(.workoutDeleted(finishedAt: id)) }
        return isDeleted
    }

    var emptyBarQuestions: [EmptyBarQuestion] { editor.emptyBarQuestions(for: plan, history: workouts) }

    func answerEmptyBarQuestions(_ answers: [Exercise.ID: Bool]) async {
        await change(to: editor.answering(answers, in: plan, history: workouts))
    }

    /// The trained model orders the choices, so they are found away from the main actor.
    func alternatives(to id: Exercise.ID, onDay day: TrainingDay.ID) async -> [SwapOption] {
        await Self.alternatives(to: id, onDay: day, in: plan, history: workouts, editor: editor)
    }

    @concurrent private static func alternatives(
        to id: Exercise.ID, onDay day: TrainingDay.ID, in plan: TrainingPlan, history: [WorkoutLog], editor: any TrainingPlanEditing
    ) async -> [SwapOption] {
        editor.alternatives(to: id, onDay: day, in: plan, history: history, hurts: false)
    }

    /// Changes the plan from now on. Results of the old exercise stay in the history.
    /// - Returns: the planned new exercise, or nil when it is not possible or was not saved.
    func swap(_ id: Exercise.ID, for option: SwapOption, onDay day: TrainingDay.ID) async -> PlannedExercise? {
        var next = plan
        if option.exercise.isChoice(for: plan.profile.limitations) {
            next.wishes.careful = (next.wishes.careful ?? []).union([option.id])
        } else if option.needsConfirmation {
            next.emptyBarAnswers[option.id] = .yes
        }
        next = editor.replacing(id, with: option.id, onDay: day, in: next)
        let item = next.schedule.days.first { $0.id == day }?.exercises.first { $0.exerciseID == option.id }
        guard let item, await change(to: next) else { return nil }
        await note(.swapped(from: id, to: option.id, day: day))
        return item
    }

    func setStep(_ step: Double, for id: Exercise.ID) async -> Bool {
        await change(to: editor.settingStep(step, for: id, in: plan))
    }

    /// - Parameter weight: of the last plate, or nil when there is more after all.
    func setHeaviest(_ weight: Double?, for id: Exercise.ID) async -> Bool {
        await change(to: editor.settingHeaviest(weight, for: id, in: plan))
    }

    /// - Parameter number: a machine used before, or nil for a new one.
    func selectMachine(_ number: Int?, for id: Exercise.ID) async -> Bool {
        await change(to: editor.selectingMachine(number, for: id, in: plan))
    }

    /// The plates of the gym are in another unit. Finished workouts stay as they were.
    func setWeightUnit(_ unit: WeightUnit) async {
        guard unit != plan.profile.weightUnit else { return }
        var next = plan
        next.profile.gymUnit = unit
        await change(to: next)
    }

    var extras: [Exercise] { editor.extras(for: plan) }
    func prescribed(_ exercise: Exercise) -> PlannedExercise { editor.prescribed(exercise, in: plan) }

    // MARK: Plan changes

    /// The plan as it would be, to show it before anything is saved.
    func preview(_ changes: [PlanChange], on date: Date) -> TrainingPlan? {
        editor.changing(changes, in: plan, history: workouts, on: date)
    }

    /// A workout in progress has to be finished first, because the plan under it would change.
    func apply(_ changed: TrainingPlan) async -> Bool {
        guard draft == nil, await change(to: changed) else { return false }
        if let entry = changed.changes.first { await note(.planChanged(entry.changes)) }
        return true
    }

    /// Kept when a workout was done after the change, since it belongs to the changed plan.
    var canUndoChange: Bool {
        guard draft == nil, let last = plan.changes.first, last.before != nil else { return false }
        return !workouts.contains { $0.finishedAt > last.date }
    }

    func undoChange() async -> Bool {
        guard canUndoChange, let last = plan.changes.first, await change(to: editor.undoing(in: plan)) else { return false }
        await note(.changeUndone(last.changes))
        return true
    }

    /// A workout in progress belongs to this plan, so it has to be finished or discarded first.
    var canBringBackPreviousPlan: Bool { draft == nil && previousPlan.map { editor.canRun($0, history: workouts) } ?? false }

    // MARK: Breaks, lighter weeks and tips

    /// - Parameter trained: true when the user trained and only forgot to log it.
    func answer(_ question: BreakRules.Question, trained: Bool) async {
        await change {
            $0.answeredBreak = AnsweredBreak(last: question.last, isLong: question.isLong)
            if trained { $0.unloggedBreaks.insert(question.last) }
        }
        await note(.breakAnswered(trained: trained, isLong: question.isLong))
    }

    /// Saves a workout the user forgot to log.
    func add(_ draft: WorkoutDraft, finishedAt date: Date) async -> Bool {
        await attempt(.notSaved) {
            let workout = draft.log(finishedAt: date, isLoggedLater: true)
            try await repository.add(workout)
            previousPlan = nil
            workouts = (workouts + [workout]).sorted { $0.finishedAt > $1.finishedAt }
            forgetPredictions()
            logger.record(.workoutLoggedLater)
        }
    }

    func setSkipsLighterWeek(_ skips: Bool) async {
        await change { $0.skippedLighterBlock = skips ? $0.block : nil }
        await note(.lighterWeekSkipped(skips))
    }

    func markSeen(_ tip: Tip) async {
        guard !plan.seenTips.contains(tip) else { return }
        await change { $0.seenTips.insert(tip) }
    }

    private func change(_ edit: (inout TrainingPlan) -> Void) async {
        var next = plan
        edit(&next)
        await change(to: next)
    }

    /// The log of decisions. A failure is only logged, because nothing the user sees depends on it.
    func note(_ kind: TrainingEvent.Kind) async {
        logger.record(kind.appEvent)
        do {
            try await repository.add(TrainingEvent(date: now(), kind: kind))
        } catch {
            logger.report(.eventNotSaved, cause: error)
        }
    }

    func dismissNotice() async {
        var next = plan
        next.notice = nil
        await change(to: next)
    }

    @discardableResult
    private func change(to next: TrainingPlan) async -> Bool {
        await attempt(.notSaved) {
            try await repository.save(next)
            plan = next
            refreshPredictions()
        }
    }

    /// - Returns: true when the next block is saved.
    @discardableResult
    func startNextBlock(with answer: NewBlockAnswer = .nothing) async -> Bool {
        guard progress.currentWeek == nil,
            await change(to: editor.startingNextBlock(plan, with: answer, history: workouts, on: now()))
        else { return false }
        await note(.blockStarted(plan.block))
        if !answer.changes.isEmpty { await note(.planChanged(answer.changes)) }
        return true
    }

    func confirmBodyWeight(on date: Date) async { await change { $0.profile.weightCheckedAt = date } }

    private func attempt(_ failure: TrainingStoreError, _ work: () async throws -> Void) async -> Bool {
        do {
            try await work()
            return true
        } catch {
            report(failure, cause: error)
            return false
        }
    }

    private func report(_ error: TrainingStoreError, cause: any Error) {
        logger.report(error.problem, cause: cause)
        self.error = error
    }
}
