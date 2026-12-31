extension AdjustOption {
    var elementID: ElementID {
        switch self {
        case .shorter(let minutes): .timeLimit(minutes: minutes)
        case .sore(let area): .soreArea(area.rawValue)
        case .tired: .tired
        case .stillIll: .stillIll
        case .recovered: .recovered
        case .tooEasy: .tooEasy
        case .tooHard: .tooHard
        case .hurts(let area): .hurtingArea(area.rawValue)
        case .swap(_, let new): .exerciseChoice(new)
        case .focus(let muscle): .moreWork(for: muscle.rawValue)
        case .skip: .leaveOut
        case .lighten: .makeEasier
        }
    }
}
