/// Muscles a week is judged by, finer than the groups it is planned with. The small ones do not count.
enum CoveredMuscle: CaseIterable, Sendable {
    case quads, hamstrings, glutes, chest, back, shoulders, core
}

extension Exercise {
    /// The main muscles this exercise is an exercise for.
    var covers: Set<CoveredMuscle> {
        switch mainMuscle {
        // Squats and lunges work the glutes too. Holding still or straightening the knee does not count.
        case .quads: (pattern == .squat || pattern == .lunge) && !isTimed ? [.quads, .glutes] : [.quads]
        case .hamstrings: pattern == .hinge ? [.hamstrings, .glutes] : [.hamstrings]
        case .glutes, .hipAbductors: [.glutes]
        case .chest: [.chest]
        case .back: [.back]
        case .shoulders: [.shoulders]
        case .core: [.core]
        // A bird dog steadies the back, it does not train it like a row.
        case .lowerBack, .adductors, .calves, .biceps, .triceps: []
        }
    }
}

/// How often a week trains each main muscle, and how much work it is in all.
struct WeeklyMuscleCoverage: Sendable {
    enum Work: Sendable { case less, same, more }

    /// Our own judgement: a smaller difference counts as about the same.
    private static let shareOfSetsThatCountsAsSame = 0.05

    let sets: Int
    private let workouts: [CoveredMuscle: Int]

    init(_ schedule: WeekSchedule, catalog: ExerciseCatalog) {
        sets = schedule.days.flatMap(\.exercises).map(\.sets).reduce(0, +)
        workouts = schedule.days.reduce(into: [:]) { result, day in
            for muscle in day.exercises.compactMap({ catalog[$0.exerciseID]?.covers }).reduce(into: Set(), { $0.formUnion($1) }) {
                result[muscle, default: 0] += 1
            }
        }
    }

    var never: [CoveredMuscle] { CoveredMuscle.allCases.filter { workouts[$0] == nil } }
    var once: [CoveredMuscle] {
        CoveredMuscle.allCases.filter { workouts[$0].map { $0 < PlanConstants.timesPerWeekEachMuscleShouldBeTrained } ?? false }
    }

    func work(comparedWith before: WeeklyMuscleCoverage) -> Work {
        let change = Double(sets - before.sets)
        guard abs(change) > Double(before.sets) * Self.shareOfSetsThatCountsAsSame else { return .same }
        return change < 0 ? .less : .more
    }
}
