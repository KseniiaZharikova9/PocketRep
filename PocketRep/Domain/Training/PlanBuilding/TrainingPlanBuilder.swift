/// Builds a week of training. The rules say which muscles come on which day and what an exercise is done with.
/// Which exercises they are is decided by an `ExerciseChoosing`.
///
/// Every major muscle group is trained at least twice a week, following the ACSM 2026
/// position stand. Set targets are close to its guidance.
struct TrainingPlanBuilder: Sendable {
    private let chooser: any ExerciseChoosing
    private let prescriber: SetsAndRepsRules
    private let order: ExerciseOrderRules
    private let balance: WeeklyVolumeRules
    private let mostExercisesOfBeginners: Int

    /// - Parameter chooser: the fixed rotation when there is none.
    init(rules: TrainingRules, chooser: (any ExerciseChoosing)? = nil) {
        self.chooser = chooser ?? RotationExerciseChooser(selector: rules.selector)
        order = rules.order
        prescriber = SetsAndRepsRules(rules: rules)
        balance = WeeklyVolumeRules(rules: rules)
        mostExercisesOfBeginners = rules.scheme.mostExercisesOfBeginners
    }

    /// - Parameter known: exercises of the last plan, used again where they fit.
    /// - Parameter avoided: used only when there is nothing else.
    func makeSchedule(
        for profile: UserProfile, stage: Int = 1, wishes: PlanWishes = PlanWishes(), known: Set<Exercise.ID> = [],
        avoided: Set<Exercise.ID> = []
    ) throws(PlanError) -> WeekSchedule {
        guard profile.isWithinSupportedRange else { throw .profileOutOfRange }

        let template = WeekTemplate(for: profile, mostExercisesOfBeginners: mostExercisesOfBeginners)
        let chosen = try chooser.exercises(
            for: template.days.map(\.muscles),
            request: ExerciseRequest(profile: profile, wishes: wishes, known: known, avoided: avoided))
        guard chosen.count == template.days.count else { throw .generationFailed }
        var days: [TrainingDay] = []
        var gaps: [TrainingDay.ID] = []

        for (index, day) in template.days.enumerated() {
            var planned: [PlannedExercise] = []
            var trained: Set<MuscleGroup> = []
            var waiting = chosen[index]
            for muscle in day.muscles {
                guard let place = waiting.firstIndex(where: { $0.muscle == muscle }) else {
                    // Small groups are extra work, and a second exercise is only for variety.
                    if muscle == .quads, trained.contains(muscle) { gaps.append(index + 1) }
                    if muscle.isSmall || trained.contains(muscle) { continue }
                    throw .noSafeExercise(muscle)
                }
                trained.insert(muscle)
                planned.append(prescriber.prescribe(waiting.remove(at: place), profile: profile))
            }
            days.append(TrainingDay(id: index + 1, focus: day.focus, exercises: order.sorted(planned, first: wishes.emphasis)))
        }
        let schedule = balance.filling(gaps, in: WeekSchedule(days: days), profile: profile, wishes: wishes, confirmed: [])
        return wishes.emphasis.map { balance.emphasizing($0, in: schedule, profile: profile, wishes: wishes, confirmed: [], stage: stage) }
            ?? balance.withinTime(schedule, profile: profile, emphasis: nil)
    }
}
