/// One change to a plan, as it is listed on the plan screen.
enum PlanChange: Codable, Hashable, Sendable {
    case goal(Goal)
    case experience(Experience)
    case days(Int)
    case split(TrainingSplit)
    case protected(Set<Limitation>)
    /// Protects one more area and keeps the block going.
    case hurts(Limitation)
    case leaveOut(Exercise.ID)
    case include(Exercise.ID)
    case emphasize(MuscleGroup)
    case replace(Exercise.ID, with: Exercise.ID)
    case adjust(NextWorkoutAdjustment.Kind)
    /// From this weight the exercise is built up again.
    case lighterStart(Exercise.ID, weightKg: Double)
    case age(Int)
    /// Only read from what was saved when the app asked for the year of birth.
    case birthYear(Int)
    case bodyWeight(Double)
    /// Other exercises for the same answers.
    case newPlan

    /// These make a new plan, which starts a new block. The others keep the block going.
    var startsNewBlock: Bool {
        switch self {
        case .goal, .experience, .days, .split, .protected, .newPlan: true
        case .hurts, .leaveOut, .include, .emphasize, .replace, .adjust, .lighterStart, .age, .birthYear, .bodyWeight: false
        }
    }
}
