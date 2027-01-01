import Foundation
import Observation

@MainActor
@Observable
final class WorkoutViewModel: Identifiable {
    enum WeightNote { case lighterBar, noWeight, noHelp }

    let day: TrainingDay
    private(set) var isSaving = false
    private(set) var summary: WorkoutSummaryViewModel?

    /// Set once, when the first rest starts and the user was never asked about alerts.
    var asksAboutAlerts = false

    private var draft: WorkoutDraft {
        didSet {
            store.record(draft)
            if draft.restEndsAt != oldValue.restEndsAt || draft.pausedAt != oldValue.pausedAt { restChanged() }
            activity?.update(self)
        }
    }
    /// The set the user opened by hand. Without one, the first set that is not done is current.
    private var openedSet: WorkoutDraft.Row.ID?
    /// The exercise as it was before its last mark was taken off, until something else happens.
    private var unmarked: Unmarked?
    private var foundSwaps: FoundSwaps?
    private let store: TrainingStore
    private let workoutBuilder: NextWorkoutBuilder
    private let alerts: any RestNotifying
    private let sound: (any RestSoundPlaying)?
    /// The workout on the Lock Screen. Nil where there is none.
    private let activity: (any WorkoutActivityPresenting)?
    private let now: () -> Date

    init(
        draft: WorkoutDraft, day: TrainingDay, store: TrainingStore, workoutBuilder: NextWorkoutBuilder, alerts: any RestNotifying,
        sound: (any RestSoundPlaying)? = nil, activity: (any WorkoutActivityPresenting)? = nil, now: @escaping () -> Date
    ) {
        self.day = day
        self.draft = draft
        self.store = store
        self.now = now
        self.workoutBuilder = workoutBuilder
        self.alerts = alerts
        self.sound = sound
        self.activity = activity
        store.record(draft)
        activity?.begin(self)
    }

    // MARK: State for the screen

    var startedAt: Date { draft.startedAt }
    /// The start without the pauses, for the clock.
    var clockStart: Date { draft.clockStart }
    var pausedAt: Date? { draft.pausedAt }
    /// Stands still during a pause.
    var clockNow: Date { pausedAt ?? now() }
    var index: Int { draft.index }
    var hasProgress: Bool { draft.hasProgress }
    /// Nothing would be lost by closing.
    var isUntouched: Bool { !draft.isBegun && draft.walks?.contains { $0.startedAt != nil || $0.outcome != nil } != true }
    var openSetCount: Int { draft.openSetCount }
    var entries: [WorkoutEntry] { draft.entries.compactMap(entry) }
    var current: WorkoutEntry? { draft.entries.indices.contains(index) ? entry(draft.entries[index]) : nil }

    /// Nil when no rest is running.
    var restEndsAt: Date? { draft.restEndsAt.flatMap { $0 > clockNow ? $0 : nil } }

    var currentSet: WorkoutDraft.Row? {
        guard let current else { return nil }
        // Once a working set is done, a warm-up that was left out is not asked for again.
        return current.sets.first { $0.id == openedSet } ?? nextSet(of: current)
    }

    private func nextSet(of entry: WorkoutEntry) -> WorkoutDraft.Row? {
        (entry.doneCount > 0 ? entry.working : entry.sets).first { !$0.isDone }
    }

    /// True while a set that is already done is open to correct its numbers.
    var correctsDoneSet: Bool { currentSet?.isDone == true }

    /// For the Lock Screen, where nothing can be corrected.
    var setToDo: WorkoutDraft.Row? { correctsDoneSet ? current.flatMap(nextSet) : currentSet }

    /// The same set of the last workout with this exercise. Nil for the warm-up, which is not kept.
    var lastResult: SetLog? {
        guard let current, let set = currentSet, let place = current.working.firstIndex(where: { $0.id == set.id }),
            let sets = current.last?.sets, sets.indices.contains(place)
        else { return nil }
        return sets[place]
    }

    /// The one thing the panel at the bottom asks for.
    enum PanelContent: Equatable { case nothing, set, firstSetQuestion, repsInReserveQuestion, next, finish }

    var panel: PanelContent {
        guard walk == nil, let current else { return .nothing }
        if openedSet != nil { return .set }
        if asksFirstSetAnswer { return .firstSetQuestion }
        if asksRepsInReserveNow { return .repsInReserveQuestion }
        if current.isDone { return nextIndex == nil ? .finish : .next }
        // During the rest the clock is enough. The next set is in the list above.
        return restEndsAt == nil ? .set : .nothing
    }

    /// Only right after the set it is about, as long as nobody answered.
    private var asksRepsInReserveNow: Bool {
        guard asksRepsInReserve, repsInReserveAnswer == nil, let current, current.isDone || restEndsAt != nil else { return false }
        let asked = current.middle ?? current.working.last
        return current.working.last(where: \.isDone)?.id == asked?.id
    }

    /// The next exercise with sets to do. Skipped ones come back at the end.
    var nextIndex: Int? {
        let open = draft.entries.indices.filter { $0 != index && !draft.entries[$0].isDone }
        return open.first { $0 > index } ?? open.first
    }

    // MARK: Sets

    /// Opens a set to change its numbers. A set that is done stays done.
    func open(_ id: WorkoutDraft.Row.ID) {
        openedSet = id
        unmarked = nil
        activity?.update(self)
    }

    /// The numbers are already saved.
    func closeSet() {
        openedSet = nil
        activity?.update(self)
    }

    /// The circle of a set: marks it, or takes the mark off.
    func toggleSet(_ id: WorkoutDraft.Row.ID) {
        guard let row = current?.sets.first(where: { $0.id == id }) else { return }
        guard row.isDone else { return complete(row) }
        let before = Unmarked(index: index, entry: draft.entries[index], restEndsAt: draft.restEndsAt)
        undoSet(id)
        openedSet = nil
        unmarked = before
    }

    private struct Unmarked {
        let index: Int
        let entry: WorkoutDraft.Entry
        let restEndsAt: Date?
    }

    var canBringBackMark: Bool { unmarked?.index == index }

    /// For a mark that was taken off by mistake.
    func bringBackMark() {
        guard let unmarked, unmarked.index == index else { return }
        var draft = draft
        draft.entries[index] = unmarked.entry
        draft.restEndsAt = unmarked.restEndsAt
        self.unmarked = nil
        openedSet = nil
        self.draft = draft
    }

    /// The working sets that are still to come move along, so their weights keep rising. Finished sets and the warm-up stay.
    func changeWeight(up: Bool) {
        guard let set = currentSet, let current, current.exercise.usesWeight,
            let new = SetLimits.weight(set.weightKg, up: up, steps: current.steps)
        else { return }
        unmarked = nil
        update {
            $0.id == set.id
        } change: {
            $0.weightKg = new
        }
        guard !set.isWarmUp, !set.isDone, new != set.weightKg else { return }
        update {
            $0.id > set.id && !$0.isDone
        } change: {
            $0.weightKg = SetLimits.weight($0.weightKg, up: up, steps: current.steps) ?? new
        }
    }

    /// A weight the user typed. The working sets that are still to come move by the same amount, on real steps.
    func enterWeight(_ weight: Double) {
        guard let set = currentSet, let current, current.exercise.usesWeight else { return }
        let new = SetLimits.entered(weight, steps: current.steps), change = new - (set.weightKg ?? new)
        unmarked = nil
        update {
            $0.id == set.id
        } change: {
            $0.weightKg = new
        }
        guard !set.isWarmUp, !set.isDone, change != 0 else { return }
        update {
            $0.id > set.id && !$0.isDone
        } change: {
            $0.weightKg = SetLimits.entered(current.steps.nearest(($0.weightKg ?? new) + change), steps: current.steps)
        }
    }

    func changeCount(up: Bool) {
        guard let set = currentSet, let exercise = current?.exercise else { return }
        enterCount(SetLimits.count(set.count, up: up, isTimed: exercise.isTimed))
    }

    func enterCount(_ count: Int) {
        guard let set = currentSet else { return }
        let new = SetLimits.entered(count)
        unmarked = nil
        update {
            $0.id == set.id
        } change: {
            $0.count = new
        }
    }

    func completeSet() {
        guard let set = currentSet else { return }
        if set.isDone { closeSet() } else { complete(set) }
    }

    /// Marks a set as done and starts the rest, unless nothing is left to rest for.
    private func complete(_ set: WorkoutDraft.Row) {
        guard let current else { return }
        unmarked = nil
        let rest = set.isWarmUp ? WorkoutConstants.restAfterWarmUpInSeconds : current.planned.restSeconds
        var draft = draft
        draft.resume(at: now())
        openedSet = nil
        draft.entries[index].sets.change {
            $0.id == set.id
        } to: {
            $0.isDone = true
            $0.doneAt = now()
        }
        draft.restEndsAt = draft.openSetCount == 0 ? nil : now().addingTimeInterval(TimeInterval(rest))
        self.draft = draft
        // Fewer reps than planned is already the answer.
        if asksFirstSetAnswer, set.count < set.plannedCount ?? current.planned.target.lowerBound { answer(.zeroToOne) }
    }

    func undoSet(_ id: WorkoutDraft.Row.ID) {
        openedSet = id
        update {
            $0.id == id
        } change: {
            $0.isDone = false
            $0.doneAt = nil
        }
        if let current, current.firstSetAnswer != nil, current.doneCount == 0 { takeBackFirstSetAnswer(current) }
        // The answer was about the set as it was.
        if !asksRepsInReserve, draft.entries[index].repsInReserveAnswer != nil { draft.entries[index].repsInReserveAnswer = nil }
        endRest()
    }

    /// The first workout with a weight is for finding the right one. Asked after the first set.
    var asksFirstSetAnswer: Bool {
        guard let current, current.last == nil, current.firstSetAnswer == nil, current.doneCount == 1, !current.isDone else { return false }
        return current.working.first(where: \.isDone)?.weightKg != nil
    }

    /// Changes only the sets that are still to come, and only where the answer asks for it.
    func answer(_ firstSetAnswer: FirstSetAnswer) {
        guard asksFirstSetAnswer, let current, let first = current.working.first(where: \.isDone) else { return }
        func corrected(_ set: WorkoutDraft.Row) -> SetLog? {
            let planned = SetLog(count: set.count, weightKg: set.weightKg)
            let next = workoutBuilder.firstSetCorrection.corrected(
                planned, after: SetLog(count: first.count, weightKg: first.weightKg), answer: firstSetAnswer, steps: current.steps)
            return next == planned ? nil : next
        }
        var draft = draft
        draft.entries[index].firstSetAnswer = firstSetAnswer
        if let middle = current.middle, !middle.isDone {
            if let next = corrected(middle) {
                replaceOpenSets(in: &draft, weightKg: next.weightKg ?? 0, extraReps: next.count - middle.count, of: current)
            }
        } else {
            // Two equal sets, or a workout from an earlier version.
            draft.entries[index].sets.change {
                !$0.isDone && !$0.isWarmUp
            } to: { set in
                guard let next = corrected(set) else { return }
                set.suggest(PlannedSet(kind: .working, count: next.count, weightKg: next.weightKg))
            }
        }
        self.draft = draft
    }

    /// The sets to come are as they were before the answer, so the next answer does not add to it. What the user changed stays.
    private func takeBackFirstSetAnswer(_ entry: WorkoutEntry) {
        var draft = draft
        draft.entries[index].firstSetAnswer = nil
        draft.entries[index].sets.change {
            !$0.isDone && !$0.isWarmUp && $0.count == $0.plannedCount && $0.weightKg == $0.plannedWeightKg
        } to: { row in
            if let set = entry.weightSuggestion.sets.first(where: { $0.role == row.role && $0.kind == .working }) { row.suggest(set) }
        }
        self.draft = draft
    }

    /// The sets that are still to come, around a new weight of the middle one.
    private func replaceOpenSets(in draft: inout WorkoutDraft, weightKg: Double, extraReps: Int, of entry: WorkoutEntry) {
        let profile = store.plan.profile
        let sets = workoutBuilder.scheme.sets(
            of: entry.id, weightKg: weightKg, mode: entry.weightSuggestion.mode, count: entry.working.count,
            extraReps: entry.weightSuggestion.extraReps + extraReps,
            person: .init(age: profile.age, goal: profile.goal), steps: entry.steps)
        draft.entries[index].sets.change {
            !$0.isDone && !$0.isWarmUp
        } to: { row in
            if let set = sets.first(where: { $0.role == row.role }) { row.suggest(set) }
        }
    }

    /// Optional, after the middle set. It decides how the weight goes on.
    var asksRepsInReserve: Bool {
        guard let current, current.exercise.usesWeight, !current.exercise.isTimed else { return false }
        let asked = current.middle ?? (current.working.contains { $0.role != nil } ? nil : current.working.last)
        return asked.map { $0.isDone && $0.weightKg != nil } ?? false
    }

    var repsInReserveAnswer: RepsInReserveAnswer? { draft.entries.indices.contains(index) ? draft.entries[index].repsInReserveAnswer : nil }

    /// Tapping the chosen answer again takes it back.
    func answer(_ answer: RepsInReserveAnswer) {
        guard asksRepsInReserve else { return }
        draft.entries[index].repsInReserveAnswer = repsInReserveAnswer == answer ? nil : answer
    }

    /// What the current weight means for the equipment.
    var weightNote: WeightNote? {
        guard let exercise = current?.exercise, let weight = currentSet?.weightKg else { return nil }
        switch exercise.load {
        case .assistance: return weight == 0 ? .noHelp : nil
        case .dumbbells, .singleDumbbell: return weight == 0 ? .noWeight : nil
        case .barbell: return weight < exercise.load.rules(in: store.plan.profile.weightUnit).emptyBarKg ?? 0 ? .lighterBar : nil
        case .bodyweight, .smith, .plates, .stack, .cable: return nil
        }
    }

    /// What the app would ask for in an exercise that is not in the workout yet.
    func firstWeight(_ exercise: Exercise) -> Double? {
        let machine = store.plan.machine(for: exercise.id).current
        return workoutBuilder.lastWeight(of: exercise.id, machine: machine, in: store.workouts)
            ?? workoutBuilder.starting.firstWeight(for: exercise, profile: store.plan.profile, stepKg: nil)
    }

    // MARK: Walks

    /// The walk to do now. Nil while there are sets to do.
    var walk: WalkState? { draft.openWalk }

    func startWalk() {
        let now = now()
        resume()
        draft.changeOpenWalk { $0.startedAt = now }
    }

    func endWalk(_ outcome: WalkState.Outcome) {
        let now = now()
        resume()
        draft.changeOpenWalk { ($0.outcome, $0.endedAt) = (outcome, now) }
        if draft.restEndsAt != nil { draft.restEndsAt = nil }
    }

    // MARK: Tips and extras

    /// The one new thing of this workout.
    var tip: Tip? { draft.tip.flatMap { store.plan.seenTips.contains($0) ? nil : $0 } }
    var seenTips: [Tip] { Tip.allCases.filter(store.plan.seenTips.contains) }
    func dismissTip() async { if let tip { await store.markSeen(tip) } }

    /// Hip abduction as an easy opener for a bridge later in the workout.
    var isOpener: Bool {
        current?.exercise.pattern == .hipAbduction && entries.dropFirst(index + 1).contains { $0.exercise.pattern == .hipThrust }
    }

    var extraOptions: [Exercise] {
        let inUse = Set(draft.entries.map(\.exerciseID))
        return store.extras.filter { !inUse.contains($0.id) }
    }

    /// Only for this workout. The plan stays as it is.
    func addExtra(_ exercise: Exercise) {
        let planned = workoutBuilder.workout(store.prescribed(exercise), loadReduction: draft.loadReduction)
        var draft = draft
        draft.entries.append(entryBuilder.draftEntry(for: planned, exercise))
        draft.index = draft.entries.count - 1
        openedSet = nil
        self.draft = draft
    }

    // MARK: Rest and exercises

    func allowAlerts() async {
        await alerts.ask()
        restChanged()
    }

    func declineAlerts() { alerts.decline() }

    private func restChanged() {
        guard pausedAt == nil, let end = restEndsAt, let exercise = current?.exercise else { return alerts.cancel() }
        alerts.schedule(at: end, exercise: exercise.name)
        Task { if await alerts.shouldAsk() { asksAboutAlerts = true } }
    }

    /// The time is over, not skipped. Says so aloud, unless the app slept through that moment.
    func restIsOver() {
        if let end = draft.restEndsAt, now().timeIntervalSince(end) < WorkoutConstants.secondsInWhichTheRestSoundIsUseful { sound?.play() }
        endRest()
    }

    func endRest() { if draft.restEndsAt != nil { draft.restEndsAt = nil } }

    func extendRest() {
        guard let end = restEndsAt else { return }
        draft.restEndsAt = end.addingTimeInterval(TimeInterval(WorkoutConstants.restExtensionInSeconds))
    }

    func goToNext() { if let nextIndex { show(nextIndex) } }

    func show(_ index: Int) {
        guard draft.entries.indices.contains(index) else { return }
        openedSet = nil
        unmarked = nil
        draft.index = index
    }

    // MARK: Pause and Lock Screen

    func refreshActivity() { activity?.update(self) }

    func pause() {
        let now = now()
        draft.pause(at: now)
    }

    func resume() {
        let now = now()
        if pausedAt != nil { draft.resume(at: now) }
    }

    // MARK: Swapping

    var protectedAreas: Set<Limitation> { store.plan.profile.limitations }

    /// What the choices of a swap depend on. When it changes, they have to be found again.
    struct SwapQuestion: Equatable {
        let exercise: Exercise.ID
        let plan: TrainingPlan
        let history: [WorkoutLog]
    }

    private struct FoundSwaps {
        let exercise: Exercise.ID
        let options: [SwapOption]
    }

    private var currentID: Exercise.ID? { draft.entries.indices.contains(index) ? draft.entries[index].exerciseID : nil }
    var swapQuestion: SwapQuestion? { currentID.map { SwapQuestion(exercise: $0, plan: store.plan, history: store.workouts) } }
    /// False until the choices for the current exercise are found.
    var knowsSwapOptions: Bool { foundSwaps != nil && foundSwaps?.exercise == currentID }

    /// Empty until `findSwapOptions` is done. Choices for another exercise are never shown.
    var swapOptions: [SwapOption] {
        guard knowsSwapOptions, let foundSwaps else { return [] }
        let inUse = Set(draft.entries.map(\.exerciseID))
        return foundSwaps.options.filter { !inUse.contains($0.id) }
    }

    func findSwapOptions() async {
        guard let exercise = currentID else { return }
        let options = await store.alternatives(to: exercise, onDay: draft.position.day)
        if !Task.isCancelled { foundSwaps = FoundSwaps(exercise: exercise, options: options) }
    }

    /// Finished sets stay with the old exercise. The new one takes over the sets that are left.
    /// - Parameter staysInPlan: false when only this workout gets the new exercise.
    func swap(to option: SwapOption, staysInPlan: Bool) async {
        guard let old = current else { return }
        let item = staysInPlan ? await store.swap(old.id, for: option, onDay: draft.position.day) : store.prescribed(option.exercise)
        guard let item else { return }
        let planned = workoutBuilder.workout(item, loadReduction: draft.loadReduction)
        let done = old.working.filter(\.isDone)
        let entry = entryBuilder.draftEntry(for: planned, option.exercise, sets: planned.sets - done.count)
        var draft = draft
        if done.isEmpty {
            draft.entries[index] = entry
        } else {
            draft.entries[index].sets = old.sets.filter(\.isDone)
            draft.entries.insert(entry, at: index + 1)
            draft.index = index + 1
        }
        openedSet = nil
        unmarked = nil
        self.draft = draft
    }

    // MARK: Machines

    /// Nil when the weight does not depend on a machine.
    var machine: MachineSettings? {
        guard let current, current.exercise.load.rules.isMachine else { return nil }
        return store.plan.machine(for: current.id)
    }

    /// The one the − and + buttons use.
    var stepKg: Double { current?.steps.step ?? 0 }

    /// Before the first set only, so the sets of one exercise belong to one machine.
    var canChangeMachine: Bool { machine != nil && current?.isBegun == false }

    func setStep(_ step: Double) async {
        guard let current else { return }
        _ = await store.setStep(step, for: current.id)
    }

    /// What the user would mark as the last plate: the set in front, or the one done last.
    var weightOnTheMachine: Double? {
        guard let current, current.exercise.load.rules.hasPlateStack else { return nil }
        return (currentSet ?? current.working.last(where: \.isDone))?.weightKg.flatMap { $0 > 0 ? $0 : nil }
    }

    /// - Parameter weight: nil when there is more after all. Sets to come are never heavier than the last plate.
    func setHeaviest(_ weight: Double?) async {
        guard let current, await store.setHeaviest(weight, for: current.id), let weight else { return }
        update {
            !$0.isDone && ($0.weightKg ?? 0) > weight
        } change: {
            $0.weightKg = weight
        }
    }

    /// Weights of the other machine stay in the history and come back when it is chosen again.
    func selectMachine(_ number: Int?) async {
        guard canChangeMachine, let current, await store.selectMachine(number, for: current.id) else { return }
        let machine = store.plan.machine(for: current.id).current
        let target = entryBuilder.weightSuggestion(for: current.planned, current.exercise, machine: machine)
        var draft = draft
        draft.entries[index].machine = machine
        draft.entries[index].prediction = store.predictions[current.id, machine]
        draft.entries[index].sets = WorkoutDraft.Entry.rows(target.sets)
        self.draft = draft
    }

    // MARK: End

    /// Saves the sets that were done. The workout stays open if that fails.
    func finish() async {
        guard hasProgress, !isSaving, summary == nil else { return }
        isSaving = true
        defer { isSaving = false }
        let earlierWorkouts = store.workouts
        resume()
        guard let workout = await store.finish(draft, at: now()) else { return }
        alerts.cancel()
        activity?.finish(self)
        await dismissTip()
        summary = WorkoutSummaryViewModel(workout: workout, earlierWorkouts: earlierWorkouts, store: store, catalog: workoutBuilder.catalog)
    }

    func discard() async -> Bool {
        guard await store.discardDraft() else { return false }
        alerts.cancel()
        activity?.end()
        return true
    }

    /// Everything the numbers of this workout depend on, as it is now.
    private var entryBuilder: WorkoutEntryBuilder {
        WorkoutEntryBuilder(
            workoutBuilder: workoutBuilder, plan: store.plan, history: store.workouts, predictions: store.predictions,
            loadReduction: draft.loadReduction, startedAt: draft.startedAt)
    }

    private func entry(_ entry: WorkoutDraft.Entry) -> WorkoutEntry? { entryBuilder.entry(entry, on: day) }

    private func update(where matches: (WorkoutDraft.Row) -> Bool, change: (inout WorkoutDraft.Row) -> Void) {
        guard draft.entries.indices.contains(index) else { return }
        draft.entries[index].sets.change(where: matches, to: change)
    }
}

private extension Array {
    mutating func change(where matches: (Element) -> Bool, to change: (inout Element) -> Void) {
        for index in indices where matches(self[index]) { change(&self[index]) }
    }
}
