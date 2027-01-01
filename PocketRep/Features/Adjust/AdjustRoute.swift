/// Every screen of the sheet that changes the next workout or the plan.
enum AdjustRoute: Hashable {
    case topic(AdjustTopic)
    case exercises(hurts: Bool)
    case alternatives(Exercise.ID, hurts: Bool)
    case result(AdjustOption, hurts: Bool)

    var isResult: Bool {
        if case .result = self { true } else { false }
    }
}
