/// Decides which exercises suit a profile and in what order they are preferred.
struct ExerciseSelector: Sendable {
    let catalog: ExerciseCatalog
    let starting: any StartingWeightAdvising
    private let ordering = CatalogExerciseOrdering()

    init(catalog: ExerciseCatalog, starting: any StartingWeightAdvising) {
        self.catalog = catalog
        self.starting = starting
    }

    /// - Parameter confirmed: exercises the user said are possible. Protected areas still count.
    func isAllowed(_ exercise: Exercise, for profile: UserProfile, confirmed: Set<Exercise.ID> = []) -> Bool {
        if confirmed.contains(exercise.id), exercise.isChoice(for: profile.limitations) { return exercise.role != .archived }
        guard suits(exercise, profile) else { return false }
        return confirmed.contains(exercise.id)
            || (exercise.level <= profile.experience && !exercise.needsConfirmation && !isBarTooHeavy(exercise, for: profile))
    }

    /// True when a barbell exercise for this muscle was left out only because of the weight of the bar.
    func leavesOutBar(for muscle: MuscleGroup, profile: UserProfile, confirmed: Set<Exercise.ID>) -> Bool {
        catalog.exercises.contains {
            $0.muscle == muscle && $0.level <= profile.experience && suits($0, profile)
                && isBarTooHeavy($0, for: profile) && !confirmed.contains($0.id)
        }
    }

    func isBarTooHeavy(_ exercise: Exercise, for profile: UserProfile) -> Bool {
        !starting.canStart(exercise, profile: profile)
    }

    /// It can still be planned and no protected area is used.
    func suits(_ exercise: Exercise, _ profile: UserProfile) -> Bool {
        exercise.role != .archived && exercise.avoidFor.isDisjoint(with: profile.limitations)
    }

    /// The best ones first.
    func candidates(for muscle: MuscleGroup, profile: UserProfile, confirmed: Set<Exercise.ID> = []) -> [Exercise] {
        ordering.ordered(
            catalog.exercises.filter { $0.muscle == muscle && isAllowed($0, for: profile, confirmed: confirmed) }, for: profile)
    }

    /// What a plan rotates through: every movement of the muscle once, then more of the best.
    func defaults(for muscle: MuscleGroup, profile: UserProfile) -> [Exercise] {
        let all = candidates(for: muscle, profile: profile)
        let main = all.filter { $0.role == .main }
        var seen: Set<MovementPattern> = []
        let ranked = main.isEmpty ? all : main
        let varied = ranked.filter { seen.insert($0.pattern).inserted }
        let ids = Set(varied.map(\.id))
        return varied + ranked.filter { !ids.contains($0.id) }
    }
}
