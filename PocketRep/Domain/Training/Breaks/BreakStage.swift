import Foundation

/// What a break of a certain length means.
struct BreakStage: Sendable {
    /// How long workouts stay easier.
    enum Length: Sendable {
        case none
        case workouts(Int)
        case weeks(Int)
        case partOfBreak(Double, weeks: ClosedRange<Int>)
    }

    let reason: LoadReduction.Reason
    let days: ClosedRange<Int>
    let loadShare: Double
    let length: Length

    init(_ rule: RuleID, _ length: Length, in book: TrainingRuleBook) throws {
        reason =
            switch rule {
            case .twoWeeksOff: .twoWeeksOff
            case .fourWeeksOff: .fourWeeksOff
            case .eightWeeksOff: .eightWeeksOff
            case .halfYearOff: .halfYearOff
            default: .weekOff
            }
        let first = try book.count("minDays", of: rule)
        days = first...max(try book.count("maxDays", of: rule), first)
        loadShare = min(try book.value("loadFactor", of: rule), 1)
        self.length = length
    }
}
