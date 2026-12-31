import Foundation

extension RepsInReserveAnswer {
    var title: LocalizedStringResource {
        switch self {
        case .zero: .spareZero
        case .one: .spareOne
        case .two: .spareTwo
        case .three: .spareThree
        case .many: .spareMany
        }
    }
}

extension PersonalStatus {
    /// - Parameter needed: how many checks the model needs before it may help.
    func text(needed: Int) -> LocalizedStringResource {
        switch self {
        case .learning(let checked): .personalLearning(checked: checked, needed: needed)
        case .notBetter: .personalNotBetter
        case .moreAccurate: .personalMoreAccurate
        }
    }
}
