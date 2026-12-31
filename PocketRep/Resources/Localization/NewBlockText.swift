import Foundation

extension NewBlockOffer.LevelOffer {
    var question: LocalizedStringResource {
        next == .advanced ? .newBlockLevelAdvanced(months: months) : .newBlockLevelIntermediate(months: months)
    }
}

extension NewBlockOffer.ExerciseOffer.Reason {
    /// Holding a weight is normal, and no text calls it a failure.
    var text: LocalizedStringResource {
        switch self {
        case .standstill(let weeks): .newBlockWhyLighter(weeks: weeks)
        case .standstillWithoutLighterStep(let weeks): .newBlockWhySwap(weeks: weeks)
        case .standstillAgain: .newBlockWhySwapAgain
        case .noHelpNeeded: .newBlockWhyNoHelp
        case .heaviestSetting: .newBlockWhyHeaviest
        case .variety: .newBlockWhyVariety
        }
    }
}
