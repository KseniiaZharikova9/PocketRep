/// Estimates how much a person could lift with a bar. It decides only whether the app plans a barbell exercise without asking first.
/// The number is never shown: first weights come from `StartingWeightTable`. The factors are careful heuristics of this project.
struct EmptyBarRules: Sendable {
    /// Of the reference weight: what a trained man of this level can lift.
    private enum LevelFactor {
        static let intermediate = 1.4
        static let advanced = 1.8
    }

    private enum SexFactor {
        static let male = 1.0
        static let femaleUpperBody = 0.6
        static let femaleLowerBody = 0.75
    }

    private enum AgeFactor {
        static let beforeFirstReduction = 1.0
        static let afterFirstReduction = 0.85
        static let afterSecondReduction = 0.7
    }

    private enum AgeOfReduction {
        static let first = 50
        static let second = 65
    }

    private enum BodySize {
        static let centimetersPerMeter = 100.0
        static let largestBodyMassIndexThatCounts = 25.0
    }

    /// Nil for beginners, who are always asked, and for exercises without a bar.
    func load(for exercise: Exercise, profile: UserProfile) -> Double? {
        guard let share = exercise.barShare, let level = levelFactor(profile.experience) else { return nil }
        let step = exercise.load.rules.stepKg
        let exact = referenceWeightKg(profile) * share * sexFactor(profile.sex, muscle: exercise.muscle) * level * ageFactor(profile.age)
        return (exact / step).rounded(.down) * step
    }

    private func levelFactor(_ experience: Experience) -> Double? {
        switch experience {
        case .beginner: nil
        case .intermediate: LevelFactor.intermediate
        case .advanced: LevelFactor.advanced
        }
    }

    /// Body weight, capped at the weight that gives BMI 25, so extra body mass does not make the bar look lighter.
    private func referenceWeightKg(_ profile: UserProfile) -> Double {
        let meters = profile.heightCm / BodySize.centimetersPerMeter
        return min(profile.weightKg, BodySize.largestBodyMassIndexThatCounts * meters * meters)
    }

    private func sexFactor(_ sex: Sex, muscle: MuscleGroup) -> Double {
        switch sex {
        case .male: SexFactor.male
        case .female: muscle.isUpperBody ? SexFactor.femaleUpperBody : SexFactor.femaleLowerBody
        }
    }

    private func ageFactor(_ age: Int) -> Double {
        if age >= AgeOfReduction.second { return AgeFactor.afterSecondReduction }
        return age >= AgeOfReduction.first ? AgeFactor.afterFirstReduction : AgeFactor.beforeFirstReduction
    }
}
