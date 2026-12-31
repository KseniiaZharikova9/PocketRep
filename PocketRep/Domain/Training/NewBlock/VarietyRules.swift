/// When an exercise may be offered for a change although nothing is wrong with it.
struct VarietyRules: Sendable {
    struct Situation: Sendable {
        let blocksInPlan: Int
        let hasNewBestInLastBlock: Bool
        let isMainLiftForStrength: Bool
        /// Nil when nothing was offered yet.
        let blocksSinceLastOffer: Int?
    }

    let variety: ProgressRules.Variety

    func mayBeOffered(_ now: Situation) -> Bool {
        now.blocksInPlan >= variety.blocksInPlan && !now.hasNewBestInLastBlock && !now.isMainLiftForStrength
            && now.blocksSinceLastOffer.map { $0 >= variety.blocksBetweenOffers } ?? true
    }
}
