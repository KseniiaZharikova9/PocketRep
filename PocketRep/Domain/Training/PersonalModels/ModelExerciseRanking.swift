/// Asks the model the same question as for a new plan: one place for the muscle is free, and the rest of the day stays.
struct ModelExerciseRanking: ExerciseRanking {
    let catalog: ExerciseCatalog
    let scoring: any MovementScoring

    func replacements(
        for exercise: Exercise.ID, in workout: [Exercise.ID], allowed: [Exercise.ID], person: UserProfile, avoidSameMovement: Bool
    ) -> [Exercise.ID] {
        guard let replaced = catalog[exercise], let movement = scoring.movement(of: exercise) else { return [] }
        let otherMovements = Set(workout.filter { $0 != exercise }.compactMap(scoring.movement))
        guard let scores = scoring.scores(for: person, movements: otherMovements, placesLeft: [replaced.muscle: 1]) else { return [] }
        let choices = allowed.enumerated().compactMap { place, id -> Choice? in
            guard id != exercise, !workout.contains(id), let own = scoring.movement(of: id), !(avoidSameMovement && own == movement) else {
                return nil
            }
            return Choice(id: id, isTrainedToday: otherMovements.contains(own), score: scores[own] ?? -.infinity, place: place)
        }
        return choices.sorted(by: Choice.isBetter).map(\.id)
    }

    private struct Choice {
        let id: Exercise.ID
        let isTrainedToday: Bool
        let score: Double
        /// In the order of the rules.
        let place: Int

        static func isBetter(_ first: Choice, _ second: Choice) -> Bool {
            if first.isTrainedToday != second.isTrainedToday { return !first.isTrainedToday }
            return first.score == second.score ? first.place < second.place : first.score > second.score
        }
    }
}
