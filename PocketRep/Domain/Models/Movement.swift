import Foundation

/// What the body does. Exercises with the same pattern can stand in for each other.
enum MovementPattern: String, Decodable, Sendable {
    case squat, lunge, hinge, hipThrust, horizontalPush, inclinePush, verticalPush, dip, horizontalPull, verticalPull
    case kneeExtension, kneeFlexion, hipExtension, hipAbduction, hipAdduction, calfRaise
    case chestFly, rearDelt, lateralRaise, elbowFlexion, elbowExtension
    case trunkFlexion, trunkStability, trunkRotation

    var movement: Movement {
        switch self {
        case .squat, .lunge, .hinge, .hipThrust, .horizontalPush, .inclinePush, .verticalPush, .dip, .horizontalPull, .verticalPull:
            .compound
        case .kneeExtension, .kneeFlexion, .hipExtension, .hipAbduction, .hipAdduction, .calfRaise,
            .chestFly, .rearDelt, .lateralRaise, .elbowFlexion, .elbowExtension:
            .isolation
        case .trunkFlexion, .trunkStability, .trunkRotation: .core
        }
    }
}

/// In the order of a workout: several joints, one joint, core.
enum Movement: Int, Comparable, Sendable {
    case compound, isolation, core

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}
