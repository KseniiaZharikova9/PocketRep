/// Which muscles are trained on which day.
struct WeekTemplate: Sendable {
    struct Day: Sendable {
        let focus: DayFocus
        let muscles: [MuscleGroup]
    }

    let days: [Day]

    /// Every main muscle comes at least twice a week.
    /// - Parameter mostExercisesOfBeginners: how many exercises a beginner's workout has. Where the week needs more to train everything twice, it stays longer.
    init(for profile: UserProfile, mostExercisesOfBeginners: Int) {
        let week = Self.week(for: profile)
        days = profile.experience == .beginner ? Self.shortened(week, to: mostExercisesOfBeginners) : week
    }

    private static func week(for profile: UserProfile) -> [Day] {
        switch (profile.split, profile.daysPerWeek) {
        case (.fullBody, let count): Array(repeating: .full, count: count)
        case (.upperLower, ..<PlanConstants.fewestDaysForUpperLowerSplit): [.upper, .lower, .full]
        case (.upperLower, PlanConstants.daysOfUpperLowerSplitWithoutFullBodyDay): [.upper, .lower, .upper, .lower]
        case (.upperLower, _): [.upper, .lower, .full, .upper, .lower]
        }
    }

    /// Small muscles go first, then what the rest of the week still trains twice. Every workout keeps legs, a push and a pull.
    private static func shortened(_ week: [Day], to mostExercises: Int) -> [Day] {
        var week = week
        for index in week.indices {
            while week[index].muscles.count > mostExercises, let place = leastNeeded(on: index, in: week) {
                var muscles = week[index].muscles
                muscles.remove(at: place)
                week[index] = Day(focus: week[index].focus, muscles: muscles)
            }
        }
        return week
    }

    private static func leastNeeded(on index: Int, in week: [Day]) -> Int? {
        let muscles = week[index].muscles
        if let small = muscles.lastIndex(where: \.isSmall) { return small }
        func isSpare(_ muscle: MuscleGroup) -> Bool {
            let isTwiceToday = muscles.count { $0 == muscle } > 1
            return isTwiceToday
                || week.indices.count { $0 != index && week[$0].muscles.contains(muscle) }
                    >= PlanConstants.timesPerWeekEachMuscleShouldBeTrained
        }
        return inOrderOfNeed.first { muscles.contains($0) && isSpare($0) }.flatMap { muscles.lastIndex(of: $0) }
    }

    /// The legs stay with the quads, and a push with the chest or the shoulders.
    private static let inOrderOfNeed: [MuscleGroup] = [.core, .shoulders, .posteriorChain]
}

/// Six exercises at most. Small groups fill the shorter days and never replace a main one.
private extension WeekTemplate.Day {
    static let full = Self(focus: .fullBody, muscles: [.quads, .chest, .back, .posteriorChain, .shoulders, .core])
    static let upper = Self(focus: .upperBody, muscles: [.chest, .back, .shoulders, .chest, .back, .arms])
    static let lower = Self(focus: .lowerBody, muscles: [.quads, .posteriorChain, .quads, .posteriorChain, .calves, .core])
}
