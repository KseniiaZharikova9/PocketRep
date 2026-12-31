/// The questions of the sheet, the most common first.
enum AdjustTopic: Hashable, CaseIterable, Identifiable {
    case time, sore, tired, ill, hurts, weight, swap, focus, week

    var id: Self { self }
    static let today: [AdjustTopic] = [.time, .sore, .tired, .weight, .ill, .hurts]
    static let plan: [AdjustTopic] = [.swap, .focus, .week]
}
