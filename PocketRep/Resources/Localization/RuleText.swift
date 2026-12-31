import Foundation

extension RuleID {
    /// One line in plain words. "order-core-last" is "orderCoreLast" in Rules.xcstrings.
    var reason: LocalizedStringResource {
        let words = rawValue.split(separator: "-")
        let key: String = words.dropFirst().reduce(String(words.first ?? "")) { $0 + $1.capitalized }
        return LocalizedStringResource(String.LocalizationValue(key), table: "Rules")
    }
}

extension Evidence {
    var title: LocalizedStringResource {
        switch self {
        case .strong: .evidenceStrong
        case .moderate: .evidenceModerate
        case .limited: .evidenceLimited
        case .guideline: .evidenceGuideline
        case .preference: .evidencePreference
        }
    }
}

extension LoadReduction.Reason {
    var text: LocalizedStringResource {
        switch self {
        case .lighterWeek: .planLighterWeek
        case .weekOff: RuleID.weekOff.reason
        case .forgotToLog: RuleID.forgotToLog.reason
        case .twoWeeksOff: RuleID.twoWeeksOff.reason
        case .fourWeeksOff: RuleID.fourWeeksOff.reason
        case .eightWeeksOff: RuleID.eightWeeksOff.reason
        case .halfYearOff: RuleID.halfYearOff.reason
        case .mildCold: RuleID.mildCold.reason
        case .afterIllness: RuleID.afterIllness.reason
        case .tired: .easeTired
        case .sore: .easeSore
        case .shorter: .easeShorter
        case .heavier: .easeHeavier
        case .lighter: .easeLighter
        case .skipped: .easeSkipped
        }
    }
}

extension Tip {
    var title: LocalizedStringResource {
        switch self {
        case .breathing: .tipBreathing
        case .effort: .tipEffort
        case .addingWeight: .tipAddingWeight
        case .jointPain: .tipJointPain
        case .order: .tipOrder
        case .missedWorkout: .tipMissedSession
        }
    }
}
