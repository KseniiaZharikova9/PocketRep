/// Short lessons, one per workout in this order.
enum Tip: String, Codable, CaseIterable, Sendable {
    case breathing, effort, addingWeight, jointPain, order
    case missedWorkout = "missedSession"

    var rule: RuleID {
        switch self {
        case .breathing: .breathing
        case .effort: .repsInReserve
        case .addingWeight: .addWeight
        case .jointPain: .jointPain
        case .order: .compoundFirst
        case .missedWorkout: .missedWorkouts
        }
    }
}
