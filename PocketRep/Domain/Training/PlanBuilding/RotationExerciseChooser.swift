/// The fixed rules: the best exercises of every muscle take turns.
struct RotationExerciseChooser: ExerciseChoosing {
    let selector: ExerciseSelector

    func exercises(for week: [[MuscleGroup]], request: ExerciseRequest) -> [[Exercise]] {
        var usedPlaces: [MuscleGroup: Int] = [:]
        var used: [Exercise.ID: Int] = [:]
        return week.map { muscles in
            var day: [Exercise] = []
            for muscle in muscles {
                let position = usedPlaces[muscle, default: 0]
                usedPlaces[muscle] = position + 1
                guard let exercise = pick(muscle, position: position, besides: Set(day.map(\.id)), request: request, used: used) else {
                    continue
                }
                used[exercise.id, default: 0] += 1
                day.append(exercise)
            }
            return day
        }
    }

    private func pick(
        _ muscle: MuscleGroup, position: Int, besides taken: Set<Exercise.ID>, request: ExerciseRequest, used: [Exercise.ID: Int]
    ) -> Exercise? {
        let all = selector.candidates(for: muscle, profile: request.profile)
        let liked = request.withoutLeftOut(all), likedIDs = Set(liked.map(\.id))
        let wanted = all.filter { request.wishes.included.contains($0.id) }
        let defaults = selector.defaults(for: muscle, profile: request.profile).filter { likedIDs.contains($0.id) }
        let rest = defaults.filter { !request.known.contains($0.id) }
        let ranked =
            defaults.filter { request.known.contains($0.id) } + rest.filter { !request.avoided.contains($0.id) }
            + rest.filter { request.avoided.contains($0.id) }
        let options = Array((wanted + ranked.filter { !wanted.map(\.id).contains($0.id) }).prefix(PlanConstants.exerciseChoicesPerMuscle))
        // The next one in the rotation that this day does not have yet.
        let free = (options.indices.map { options[(position + $0) % options.count] } + liked).filter { !taken.contains($0.id) }
        // Protected areas can leave one main exercise. Then lighter ones take turns with it.
        return free.first { used[$0.id, default: 0] < PlanConstants.workoutsPerWeekWithSameExercise } ?? free.first
    }
}
