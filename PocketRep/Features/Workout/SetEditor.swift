import Foundation

/// Works out the sets of the exercise in front after a tap or an answer. It changes nothing itself: the view model saves the result.
struct SetEditor {
    let entry: WorkoutEntry
    let workoutBuilder: NextWorkoutBuilder
    let profile: UserProfile

    private typealias Row = WorkoutDraft.Row

    // MARK: Numbers

    /// The working sets that are still to come move along, so their weights keep rising. Finished sets and the warm-up stay.
    /// - Returns: nil when the weight cannot change.
    func changingWeight(of set: WorkoutDraft.Row, up: Bool) -> [WorkoutDraft.Row]? {
        guard entry.exercise.usesWeight, let new = SetLimits.weight(set.weightKg, up: up, steps: entry.steps) else { return nil }
        return settingWeight(new, of: set) { SetLimits.weight($0, up: up, steps: entry.steps) ?? new }
    }

    /// A weight the user typed. The working sets that are still to come move by the same amount, on real steps.
    /// - Returns: nil when the exercise has no weight.
    func enteringWeight(_ weight: Double, for set: WorkoutDraft.Row) -> [WorkoutDraft.Row]? {
        guard entry.exercise.usesWeight else { return nil }
        let new = SetLimits.entered(weight, steps: entry.steps), change = new - (set.weightKg ?? new)
        guard change != 0 else {
            return changing {
                $0.id == set.id
            } to: {
                $0.weightKg = new
            }
        }
        return settingWeight(new, of: set) {
            SetLimits.entered(entry.steps.nearest(($0 ?? new) + change), steps: entry.steps)
        }
    }

    func enteringCount(_ count: Int, for set: WorkoutDraft.Row) -> [WorkoutDraft.Row] {
        changing {
            $0.id == set.id
        } to: {
            $0.count = SetLimits.entered(count)
        }
    }

    /// Sets to come are never heavier than the last plate.
    func limitingWeight(to heaviest: Double) -> [WorkoutDraft.Row] {
        changing {
            !$0.isDone && ($0.weightKg ?? 0) > heaviest
        } to: {
            $0.weightKg = heaviest
        }
    }

    private func settingWeight(_ weight: Double, of set: Row, following: (Double?) -> Double) -> [Row] {
        let movesTheNextSets = !set.isWarmUp && !set.isDone && weight != set.weightKg
        return entry.sets.map { row in
            var row = row
            if row.id == set.id {
                row.weightKg = weight
            } else if movesTheNextSets, row.id > set.id, !row.isDone {
                row.weightKg = following(row.weightKg)
            }
            return row
        }
    }

    // MARK: Marks

    func marking(_ set: WorkoutDraft.Row, doneAt date: Date) -> [WorkoutDraft.Row] {
        changing {
            $0.id == set.id
        } to: {
            ($0.isDone, $0.doneAt) = (true, date)
        }
    }

    func unmarking(_ id: WorkoutDraft.Row.ID) -> [WorkoutDraft.Row] {
        changing {
            $0.id == id
        } to: {
            ($0.isDone, $0.doneAt) = (false, nil)
        }
    }

    // MARK: The answer after the first set

    /// Changes only the sets that are still to come, and only where the answer asks for it.
    /// - Parameter first: the set the answer is about.
    func answering(_ answer: FirstSetAnswer, after first: WorkoutDraft.Row) -> [WorkoutDraft.Row] {
        func corrected(_ set: Row) -> SetLog? {
            let planned = SetLog(count: set.count, weightKg: set.weightKg)
            let next = workoutBuilder.firstSetCorrection.corrected(
                planned, after: SetLog(count: first.count, weightKg: first.weightKg), answer: answer, steps: entry.steps)
            return next == planned ? nil : next
        }
        guard let middle = entry.middle, !middle.isDone else {
            // Two equal sets, or a workout from an earlier version.
            return changing(where: isStillToCome) { set in
                guard let next = corrected(set) else { return }
                set.suggest(PlannedSet(kind: .working, count: next.count, weightKg: next.weightKg))
            }
        }
        guard let next = corrected(middle) else { return entry.sets }
        return replacingSetsToCome(weightKg: next.weightKg ?? 0, extraReps: next.count - middle.count)
    }

    /// The sets to come are as they were before the answer, so the next answer does not add to it. What the user changed stays.
    func takingBackFirstSetAnswer() -> [WorkoutDraft.Row] {
        changing {
            isStillToCome($0) && $0.count == $0.plannedCount && $0.weightKg == $0.plannedWeightKg
        } to: { row in
            if let set = entry.weightSuggestion.sets.first(where: { $0.role == row.role && $0.kind == .working }) { row.suggest(set) }
        }
    }

    /// The sets that are still to come, around a new weight of the middle one.
    private func replacingSetsToCome(weightKg: Double, extraReps: Int) -> [Row] {
        let sets = workoutBuilder.scheme.sets(
            of: entry.id, weightKg: weightKg, mode: entry.weightSuggestion.mode, count: entry.working.count,
            extraReps: entry.weightSuggestion.extraReps + extraReps,
            person: .init(age: profile.age, goal: profile.goal), steps: entry.steps)
        return changing(where: isStillToCome) { row in
            if let set = sets.first(where: { $0.role == row.role }) { row.suggest(set) }
        }
    }

    private func isStillToCome(_ row: Row) -> Bool { !row.isDone && !row.isWarmUp }

    private func changing(where matches: (Row) -> Bool, to change: (inout Row) -> Void) -> [Row] {
        entry.sets.map { row in
            guard matches(row) else { return row }
            var row = row
            change(&row)
            return row
        }
    }
}
