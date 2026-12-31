/// Builds a week of training from fixed rules, with no language model involved.
///
/// Every major muscle group is trained at least twice a week, following the ACSM 2026
/// position stand. Set targets are close to its guidance.
struct TrainingPlanBuilder: Sendable {
    private let selector: ExerciseSelector
    private let prescriber: SetsAndRepsRules
    private let order: ExerciseOrderRules
    private let balance: WeeklyVolumeRules
    private let mostExercisesOfBeginners: Int

    init(rules: TrainingRules) {
        selector = rules.selector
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
        var usedSlots: [MuscleGroup: Int] = [:]
        var days: [TrainingDay] = []
        var used: [Exercise.ID: Int] = [:]
        var gaps: [TrainingDay.ID] = []

        for (index, day) in template.days.enumerated() {
            var planned: [PlannedExercise] = []
            var trained: Set<MuscleGroup> = []
            for muscle in day.muscles {
                let position = usedSlots[muscle, default: 0]
                usedSlots[muscle] = position + 1
                guard
                    let exercise = pick(
                        muscle, position: position, excluding: Set(planned.map(\.exerciseID)), profile: profile, wishes: wishes,
                        known: known, avoided: avoided, used: used)
                else {
                    // Small groups are extra work, and a second exercise is only for variety.
                    if muscle == .quads, trained.contains(muscle) { gaps.append(index + 1) }
                    if muscle.isSmall || trained.contains(muscle) { continue }
                    throw .noSafeExercise(muscle)
                }
                trained.insert(muscle)
                used[exercise.id, default: 0] += 1
                planned.append(
                    prescriber.prescribe(
                        exercise, profile: profile
                    ))
            }
            days.append(TrainingDay(id: index + 1, focus: day.focus, exercises: order.sorted(planned, first: wishes.emphasis)))
        }
        let schedule = balance.filling(gaps, in: WeekSchedule(days: days), profile: profile, wishes: wishes, confirmed: [])
        return wishes.emphasis.map { balance.emphasizing($0, in: schedule, profile: profile, wishes: wishes, confirmed: [], stage: stage) }
            ?? balance.withinTime(schedule, profile: profile, emphasis: nil)
    }

    private func pick(
        _ muscle: MuscleGroup, position: Int, excluding taken: Set<Exercise.ID>, profile: UserProfile, wishes: PlanWishes,
        known: Set<Exercise.ID>, avoided: Set<Exercise.ID>, used: [Exercise.ID: Int]
    ) -> Exercise? {
        let all = selector.candidates(for: muscle, profile: profile)
        // A muscle is never dropped because the user dislikes every exercise for it.
        let isLeftOut = { (exercise: Exercise) in wishes.leftOut.contains(exercise.id) && all.contains { !wishes.leftOut.contains($0.id) } }
        let wanted = all.filter { wishes.included.contains($0.id) }
        let defaults = selector.defaults(for: muscle, profile: profile).filter { !isLeftOut($0) }
        let rest = defaults.filter { !known.contains($0.id) }
        let ranked =
            defaults.filter { known.contains($0.id) } + rest.filter { !avoided.contains($0.id) } + rest.filter { avoided.contains($0.id) }
        let options = Array((wanted + ranked.filter { !wanted.map(\.id).contains($0.id) }).prefix(PlanConstants.exerciseChoicesPerMuscle))
        // The next one in the rotation that this day does not have yet.
        let free = (options.indices.map { options[(position + $0) % options.count] } + all.filter { !isLeftOut($0) }).filter {
            !taken.contains($0.id)
        }
        // Protected areas can leave one main exercise. Then lighter ones take turns with it.
        return free.first { used[$0.id, default: 0] < PlanConstants.workoutsPerWeekWithSameExercise } ?? free.first
    }
}
