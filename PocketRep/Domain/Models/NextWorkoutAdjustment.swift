import Foundation

/// A small change for the next workout or two. It ends by itself, so many of them never add up.
struct NextWorkoutAdjustment: Codable, Hashable, Sendable {
    enum Kind: Codable, Hashable, Sendable {
        /// A mild cold is no longer offered, but it can be in a saved plan.
        case mildCold, afterIllness, tired, heavier, lighter
        case sore(BodyArea)
        case shorter(minutes: Int)
        /// For an exercise that nothing else can replace.
        case skip(Exercise.ID), lighten(Exercise.ID)

        var isTime: Bool { if case .shorter = self { true } else { false } }
    }

    let kind: Kind
    let created: Date

    /// - Parameter history: finished workouts, newest first.
    func isActive(history: [WorkoutLog], now: Date, calendar: Calendar = .current) -> Bool {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: created), to: calendar.startOfDay(for: now)).day ?? 0
        return days <= BreakConstants.daysUntilAdjustmentExpires && history.count { $0.finishedAt > created } < workouts
    }

    /// Two of a kind would contradict each other, so the newer one counts.
    func isReplaced(by new: Kind) -> Bool {
        switch (kind, new) {
        case (.heavier, .lighter), (.lighter, .heavier), (.shorter, .shorter): true
        case (.skip(let old), .lighten(let new)), (.lighten(let old), .skip(let new)): old == new
        default: kind == new
        }
    }

    private var workouts: Int {
        kind == .afterIllness ? BreakConstants.workoutsAdjustedAfterIllness : BreakConstants.workoutsAdjustedForOtherReasons
    }

    func loadReduction(_ numbers: TrainingRuleValues) -> LoadReduction {
        switch kind {
        case .mildCold: LoadReduction(reason: .mildCold, loadShare: numbers.shareOfWeightWithCold, isEasierWorkout: true)
        case .afterIllness: LoadReduction(reason: .afterIllness, loadShare: numbers.shareOfWeightAfterIllness, isEasierWorkout: true)
        case .tired: LoadReduction(reason: .tired, isEasierWorkout: true)
        case .sore(let area):
            LoadReduction(reason: .sore, loadShare: BreakConstants.shareOfWeightWhenSore, isEasierWorkout: true, area: area)
        case .shorter(let minutes): LoadReduction(reason: .shorter, maxMinutes: minutes)
        case .heavier: LoadReduction(reason: .heavier)
        case .lighter: LoadReduction(reason: .lighter)
        case .skip(let id): LoadReduction(reason: .skipped, exercise: id)
        case .lighten(let id): LoadReduction(reason: .lighter, exercise: id)
        }
    }
}
