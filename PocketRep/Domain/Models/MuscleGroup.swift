import Foundation

enum MuscleGroup: String, Codable, CaseIterable, Sendable {
    case quads, posteriorChain, chest, back, shoulders, core
    /// Small groups. They get what is left after the main ones.
    case arms, calves, adductors

    static let main = allCases.filter { !$0.isSmall }

    var isSmall: Bool { self == .arms || self == .calves || self == .adductors }
    var isUpperBody: Bool { self == .chest || self == .back || self == .shoulders || self == .arms }
}

/// The muscle an exercise is really for, finer than the groups a week is planned with. A swap stays with it.
enum MainMuscle: Sendable {
    case quads, hamstrings, glutes, hipAbductors, adductors, calves, chest, back, lowerBack, shoulders, core, biceps, triceps
}

enum MovementGroup: Sendable { case legs, push, pull }
