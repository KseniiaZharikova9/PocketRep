/// The order of the exercises within one workout.
struct ExerciseOrderRules: Sendable {
    let catalog: ExerciseCatalog
    let numbers: TrainingRuleValues

    /// Exercises for several joints come first, barbell lifts before the others, and the core last.
    /// Within those, neighbours train different muscles where possible,
    /// and a muscle the user wants to work on comes early.
    func sorted(_ items: [PlannedExercise], first emphasis: MuscleGroup? = nil) -> [PlannedExercise] {
        let groups = Dictionary(grouping: items, by: rank)
        var result: [PlannedExercise] = []
        for rank in groups.keys.sorted(by: { $0.lexicographicallyPrecedes($1) }) {
            var rest = groups[rank] ?? []
            while !rest.isEmpty {
                result.append(rest.remove(at: next(in: rest, after: result.last.flatMap(muscle), first: emphasis)))
            }
        }
        return openingHipsFirst(result)
    }

    /// The muscle with the most exercises left goes first, so its exercises do not pile up at the end.
    private func next(in rest: [PlannedExercise], after last: MuscleGroup?, first emphasis: MuscleGroup?) -> Int {
        if let emphasis, last != emphasis, let index = rest.firstIndex(where: { muscle($0) == emphasis }) { return index }
        let left = Dictionary(grouping: rest, by: muscle).mapValues(\.count)
        let options = rest.indices.filter { muscle(rest[$0]) != last }
        let most = options.map { left[muscle(rest[$0]), default: 0] }.max()
        return options.first { left[muscle(rest[$0]), default: 0] == most } ?? 0
    }

    /// The owner's preference: hip abduction before any kind of bridge, well short of tired.
    private func openingHipsFirst(_ items: [PlannedExercise]) -> [PlannedExercise] {
        guard let bridge = items.firstIndex(where: { pattern($0) == .hipThrust }) else { return items }
        let opening = items.filter { pattern($0) == .hipAbduction }.map { item in
            var item = item
            item.repsInReserve = max(item.repsInReserve, numbers.repsInReserveOfOpeningExercise)
            return item
        }
        let others = { (part: ArraySlice<PlannedExercise>) in part.filter { pattern($0) != .hipAbduction } }
        return others(items[..<bridge]) + opening + others(items[bridge...])
    }

    private func rank(_ item: PlannedExercise) -> [Int] { [movement(item).rawValue, numbers.heavyFirst.contains(item.exerciseID) ? 0 : 1] }
    private func muscle(_ item: PlannedExercise) -> MuscleGroup? { catalog[item.exerciseID]?.muscle }
    private func pattern(_ item: PlannedExercise) -> MovementPattern? { catalog[item.exerciseID]?.pattern }
    private func movement(_ item: PlannedExercise) -> Movement { pattern(item)?.movement ?? .isolation }
}
