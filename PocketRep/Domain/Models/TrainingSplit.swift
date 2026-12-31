import Foundation

/// How the week is divided.
enum TrainingSplit: String, Codable, CaseIterable, Sendable {
    case fullBody, upperLower

    /// Two days cannot train every muscle twice with a split, and five full-body days leave no time to recover.
    static func choices(daysPerWeek: Int) -> [TrainingSplit] {
        switch daysPerWeek {
        case ...2: [.fullBody]
        case (PlanConstants.fewestDaysForUpperLowerSplit + 1)...: [.upperLower]
        default: allCases
        }
    }

    static func recommended(daysPerWeek: Int) -> TrainingSplit {
        daysPerWeek < PlanConstants.fewestDaysForUpperLowerSplit ? .fullBody : .upperLower
    }
}
