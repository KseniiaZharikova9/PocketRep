/// How close to failure a set may go.
struct EffortRules: Sendable {
    private static let usualRepsInReserve = 2
    private static let repsInReserveForBeginnersAndOlderPeople = 3
    private static let ageFromWhichRepsInReserveIncrease = 60

    func minimumReserve(for profile: UserProfile) -> Int {
        profile.experience == .beginner || profile.age >= Self.ageFromWhichRepsInReserveIncrease
            ? Self.repsInReserveForBeginnersAndOlderPeople : Self.usualRepsInReserve
    }
}
