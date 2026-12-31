/// The trained model chooses the movements, and the rules say what it can choose from and what a week needs.
/// The same person and wishes always give the same week.
struct ModelExerciseChooser: ExerciseChoosing {
    let selector: ExerciseSelector
    let scoring: any MovementScoring

    func exercises(for week: [[MuscleGroup]], request: ExerciseRequest) throws(PlanError) -> [[Exercise]] {
        var composer = WeekComposer(choices: choices(for: Set(week.joined()), request: request), scoring: scoring, request: request)
        var days: [[Exercise]] = []
        for muscles in week { days.append(try composer.day(muscles)) }
        return days
    }

    private func choices(for muscles: Set<MuscleGroup>, request: ExerciseRequest) -> [MuscleGroup: [ExerciseOption]] {
        Dictionary(
            uniqueKeysWithValues: muscles.map { muscle in
                let allowed = request.withoutLeftOut(selector.candidates(for: muscle, profile: request.profile))
                let hasMain = allowed.contains { $0.role == .main }
                return (
                    muscle,
                    allowed.enumerated().compactMap { place, exercise in
                        scoring.movement(of: exercise.id).map {
                            ExerciseOption(exercise: exercise, movement: $0, isMain: !hasMain || exercise.role == .main, place: place)
                        }
                    }
                )
            })
    }
}
