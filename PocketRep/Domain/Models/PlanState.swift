/// The part of a plan a change can touch, kept to undo it.
struct PlanState: Codable, Hashable, Sendable {
    let profile: UserProfile
    let schedule: WeekSchedule
    let block: Int
    let wishes: PlanWishes
    let adjustments: [NextWorkoutAdjustment]
    /// Nil in changes from earlier versions, as is the next one.
    var blockAnswers: BlockAnswers?
    var emptyBarAnswers: [Exercise.ID: EmptyBarAnswer]?

    private enum CodingKeys: String, CodingKey {
        case profile, block, wishes, adjustments, blockAnswers, emptyBarAnswers
        case schedule = "plan"
    }
}
