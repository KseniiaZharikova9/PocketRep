import Foundation

/// Turns a tapped answer into a small change of the plan.
struct AdjustmentBuilder: Sendable {
    let editor: any TrainingPlanEditing
    let workoutBuilder: NextWorkoutBuilder

    func result(for option: AdjustOption, plan: TrainingPlan, history: [WorkoutLog], now: Date) -> AdjustResult {
        switch option {
        case .shorter(let minutes): return next(.shorter(minutes: minutes), plan, history, now)
        case .sore(let area): return next(.sore(area), plan, history, now)
        case .tired: return next(.tired, plan, history, now)
        case .stillIll: return .say(.restNow)
        case .recovered: return next(.afterIllness, plan, history, now)
        case .tooEasy:
            // More weight only after a workout that was not hard.
            guard let last = history.first else { return .say(.firstSetTells) }
            guard last.effort != .hard else { return .say(.noHeavier) }
            return next(.heavier, orSay: .setDuringWorkout, plan, history, now)
        case .tooHard:
            return next(.lighter, orSay: history.isEmpty ? .nothingToLower : .noEffect, plan, history, now)
        case .hurts(let area):
            guard !plan.profile.limitations.contains(area) else { return .say(.alreadyProtected) }
            return propose(.hurts(area), plan, history, now) { after in
                [.pain] + (weeklySets(.quads, after) < weeklySets(.quads, plan) ? [.thighsGetLess] : [])
            }
        case .swap(let old, let new):
            guard plan.schedule.days.contains(where: { $0.exercises.contains { $0.exerciseID == old } }) else { return .say(.alreadyDone) }
            return propose(.replace(old, with: new), plan, history, now) { after in
                workoutBuilder.catalog[new]?.isChoice(for: after.profile.limitations) == true ? [.careful] : []
            }
        case .skip(let id): return next(.skip(id), plan, history, now)
        case .lighten(let id): return next(.lighten(id), plan, history, now)
        case .focus(let muscle):
            guard plan.wishes.emphasis != muscle else { return .say(.alreadyDone) }
            guard weeklySets(muscle, plan) > 0 else { return .say(.focusNotInWeek) }
            guard let after = editor.changing([.emphasize(muscle)], in: plan, history: history, on: now),
                weeklySets(muscle, after) > weeklySets(muscle, plan)
            else {
                return .say(editor.isStarting(plan) ? .focusTooEarly : .focusFull)
            }
            return .propose(PlanProposal(changes: [.emphasize(muscle)], before: plan, after: after, notes: [], next: nil))
        }
    }

    private func weeklySets(_ muscle: MuscleGroup, _ plan: TrainingPlan) -> Int {
        plan.schedule.weeklySets(for: muscle, in: workoutBuilder.catalog)
    }

    /// The same muscle. Days with the old exercise must not have the new one already.
    /// When it hurts, no exercise with the same movement: without another one nothing is left, and the exercise can be skipped or made lighter.
    func alternatives(to id: Exercise.ID, hurts: Bool, plan: TrainingPlan, history: [WorkoutLog]) -> [Exercise] {
        let days = plan.schedule.days.filter { $0.exercises.contains { $0.exerciseID == id } }
        guard let day = days.first else { return [] }
        let taken = Set(days.flatMap(\.exercises).map(\.exerciseID))
        let limitations = plan.profile.limitations
        return editor.alternatives(to: id, onDay: day.id, in: plan, history: history, hurts: hurts)
            .filter { !(hurts && $0.exercise.isChoice(for: limitations)) }
            .filter { (!$0.needsConfirmation || $0.exercise.isChoice(for: limitations)) && !taken.contains($0.id) }.map(\.exercise)
    }

    private func propose(
        _ change: PlanChange, _ plan: TrainingPlan, _ history: [WorkoutLog], _ now: Date, notes: (TrainingPlan) -> [AdjustNote]
    ) -> AdjustResult {
        guard let after = editor.changing([change], in: plan, history: history, on: now) else { return .say(.notPossible) }
        return .propose(PlanProposal(changes: [change], before: plan, after: after, notes: notes(after), next: nil))
    }

    private func next(
        _ kind: NextWorkoutAdjustment.Kind, orSay fallback: AdjustNote = .noEffect, _ plan: TrainingPlan, _ history: [WorkoutLog],
        _ now: Date
    ) -> AdjustResult {
        guard !plan.adjustments.contains(where: { $0.kind == kind && $0.isActive(history: history, now: now) }) else {
            return .say(.alreadyDone)
        }
        if let later = laterDay(for: kind, plan, history, now) { return .say(.trainedLater(day: later)) }
        guard let after = editor.changing([.adjust(kind)], in: plan, history: history, on: now),
            let old = facts(plan, history, now), let new = facts(after, history, now)
        else { return .say(.notPossible) }
        guard old != new else {
            if kind == .heavier,
                workoutBuilder.loadReduction(plan: after, history: history, now: now)?.parts.contains(where: \.asksForLess) == true
            {
                return .say(.easyOnPurpose)
            }
            guard kind == .heavier else { return .say(fallback) }
            if !atTheTop(old, new).isEmpty { return .say(.harderExercise) }
            let known = Set(history.flatMap(\.exercises).map(\.exerciseID))
            return .say(known.isDisjoint(with: old.exercises) ? .firstSetTells : fallback)
        }
        // A new time limit replaces the old one, so it is compared with the workout as it was before either.
        let full = kind.isTime ? facts(withoutTime(plan), history, now) : nil
        let before = full.flatMap { $0 == new ? nil : $0 } ?? old
        return .propose(
            PlanProposal(
                changes: [.adjust(kind)], before: plan, after: after, notes: notes(kind, after, old: before, new: new, history, now),
                next: .init(before: before, after: new)))
    }

    private func notes(
        _ kind: NextWorkoutAdjustment.Kind, _ after: TrainingPlan, old: WorkoutFacts, new: WorkoutFacts, _ history: [WorkoutLog],
        _ now: Date
    ) -> [AdjustNote] {
        switch kind {
        case .heavier: return atTheTop(old, new).isEmpty ? [] : [.harderExercise]
        case .lighter, .lighten:
            // Where there is no lighter weight, the repetitions go down.
            let isLess = new.targets.contains { id, target in
                old.targets[id].map { $0.weightKg == target.weightKg && target.weightKg != nil && target.count < $0.count } ?? false
            }
            return isLess ? [.fewerReps] : []
        case .shorter:
            let isRestShorter = new.restSeconds.contains { id, seconds in old.restSeconds[id].map { seconds < $0 } ?? false }
            let isOneLeft = new.exercises.count == 1 && old.exercises.count > 1
            return (isOneLeft ? [.oneExerciseLeft] : []) + (isRestShorter ? [.shorterRest] : [])
        case .mildCold, .afterIllness, .tired, .sore, .skip: return []
        }
    }

    /// Exercises that stay as they are because the plan asks for no more repetitions.
    private func atTheTop(_ old: WorkoutFacts, _ new: WorkoutFacts) -> [Exercise.ID] {
        new.exercises.filter { id in
            old.targets[id] == new.targets[id] && new.targets[id].map { $0.count >= (new.most[id] ?? .max) } ?? false
        }
    }

    /// Set when the next workout has nothing to do with the answer, but another one of the plan has.
    private func laterDay(for kind: NextWorkoutAdjustment.Kind, _ plan: TrainingPlan, _ history: [WorkoutLog], _ now: Date) -> TrainingDay
        .ID?
    {
        let progress = BlockProgress(plan: plan, workouts: history)
        guard let next = progress.nextDay, let week = progress.currentWeek else { return nil }
        let loadReduction = workoutBuilder.loadReduction(plan: plan, history: history, now: now)
        func isMeant(_ day: TrainingDay) -> Bool {
            switch kind {
            case .sore(let area): workoutBuilder.trains(area, on: workoutBuilder.workout(day, plan: plan, loadReduction: loadReduction))
            case .skip(let id), .lighten(let id): day.exercises.contains { $0.exerciseID == id }
            case .mildCold, .afterIllness, .tired, .heavier, .lighter, .shorter: true
            }
        }
        guard !isMeant(next) else { return nil }
        let open = progress.workouts(week: week).filter { $0.state == .upcoming }.map(\.day)
        return (open + plan.schedule.days).first { $0.id != next.id && isMeant($0) }?.id
    }

    private func withoutTime(_ plan: TrainingPlan) -> TrainingPlan {
        var plan = plan
        plan.adjustments.removeAll(where: \.kind.isTime)
        return plan
    }

    private func facts(_ plan: TrainingPlan, _ history: [WorkoutLog], _ now: Date) -> WorkoutFacts? {
        guard let day = BlockProgress(plan: plan, workouts: history).nextDay else { return nil }
        let loadReduction = workoutBuilder.loadReduction(plan: plan, history: history, now: now)
        let workout = workoutBuilder.workout(day, plan: plan, loadReduction: loadReduction)
        let targets = workoutBuilder.weightSuggestions(for: workout, plan: plan, history: history, loadReduction: loadReduction, now: now)
        func each<Value>(_ value: (PlannedExercise) -> Value) -> [Exercise.ID: Value] {
            Dictionary(workout.exercises.map { ($0.exerciseID, value($0)) }) { first, _ in first }
        }
        return WorkoutFacts(
            minutes: workout.estimatedMinutes, sets: workout.exercises.map(\.sets).reduce(0, +),
            exercises: workout.exercises.map(\.exerciseID),
            targets: targets.mapValues { SetLog(count: $0.count, weightKg: $0.weightKg) },
            rows: targets.mapValues(\.sets), restSeconds: each(\.restSeconds),
            most: each {
                workoutBuilder.catalog[$0.exerciseID]?.usesWeight == true
                    ? workoutBuilder.scheme.mostReps(of: $0.exerciseID) : $0.target.upperBound
            })
    }
}
