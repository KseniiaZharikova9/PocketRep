/// When to ask about the next level. It never changes by itself.
struct LevelRules: Sendable {
    /// All since the present level began.
    struct Situation: Sendable {
        let experience: Experience
        let months: Int
        let workouts: Int
        let longestBreakInDays: Int
        let blocksDone: Int
        let shareRaised: Double
        /// Nil when the user never said no.
        let blocksSinceNo: Int?
        var timesDeclined = 0
    }

    let level: ProgressRules.Level

    func question(_ now: Situation) -> Experience? {
        let next: (level: Experience, limit: ProgressRules.LevelLimit)
        switch now.experience {
        case .beginner: next = (.intermediate, level.toIntermediate)
        case .intermediate: next = (.advanced, level.toAdvanced)
        case .advanced: return nil
        }
        let isRegular = now.months >= next.limit.months && now.workouts >= next.limit.workouts && now.longestBreakInDays < level.breakDays
        let isReady = now.blocksDone >= next.limit.blocksDone ?? 0 && now.shareRaised >= next.limit.shareRaised ?? 0
        let mayAsk = now.blocksSinceNo.map { $0 >= level.blocksAfterNo.wait(afterDeclining: now.timesDeclined) } ?? true
        return isRegular && isReady && mayAsk ? next.level : nil
    }
}
