/// What the user is asked at the start of a block. One screen, and all of it can be skipped.
enum NewBlockOffer: Equatable, Sendable {
    case level(LevelOffer)
    case changes([ExerciseOffer])

    struct LevelOffer: Equatable, Sendable {
        let next: Experience
        let months: Int
    }

    struct ExerciseOffer: Equatable, Identifiable, Sendable {
        enum Reason: Equatable, Sendable {
            case standstill(weeks: Int)
            /// The weight cannot get lighter by a small step.
            case standstillWithoutLighterStep(weeks: Int)
            case standstillAgain
            case noHelpNeeded
            case heaviestSetting
            case variety

            var isStandstill: Bool {
                switch self {
                case .standstill, .standstillWithoutLighterStep, .standstillAgain: true
                case .noHelpNeeded, .heaviestSetting, .variety: false
                }
            }
        }

        let exercise: Exercise.ID
        let change: PlanChange
        let reason: Reason
        /// The user should know that the new exercise is harder than what they are used to.
        var isHarder = false

        var id: Exercise.ID { exercise }
    }

    var exercises: [ExerciseOffer] {
        switch self {
        case .level: []
        case .changes(let offers): offers
        }
    }
}

/// What the user said. Whatever is not accepted stays as it is.
struct NewBlockAnswer: Sendable {
    var offer: NewBlockOffer?
    var acceptedExercises: Set<Exercise.ID> = []
    var acceptsLevel = false
    /// Nil when it was not changed.
    var bodyWeightKg: Double?

    static let nothing = NewBlockAnswer()

    var changes: [PlanChange] {
        switch offer {
        case .level(let level): acceptsLevel ? [.experience(level.next)] : []
        case .changes(let offers): offers.filter { acceptedExercises.contains($0.id) }.map(\.change)
        case nil: []
        }
    }
}
