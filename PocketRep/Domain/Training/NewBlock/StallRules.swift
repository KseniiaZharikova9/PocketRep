import Foundation

/// How long an exercise has had no new best. Missed repetitions alone are no stall.
struct Standstill: Equatable, Sendable {
    let workouts: Int
    let days: Int

    init(_ stint: ExerciseStint, days: (_ from: Date, _ to: Date) -> Int) {
        guard let best = stint.best, let newest = stint.results.first else {
            (workouts, self.days) = (0, 0)
            return
        }
        workouts = stint.results.count { $0.date > best.date }
        self.days = days(best.date, newest.date)
    }

    func isStall(_ limit: ProgressRules.StallLimit) -> Bool {
        workouts >= limit.workoutsWithoutNewBest && days >= limit.daysWithoutNewBest
    }
}

/// What to offer for an exercise that stands still, or has no heavier weight left.
struct NextStepRules: Sendable {
    enum Step: Equatable, Sendable { case lighter, swap }

    struct Change: Equatable, Sendable {
        let answer: BlockAnswers.Answer
        let blocksAgo: Int
        var timesDeclined = 0
    }

    let stall: ProgressRules.Stall

    /// - Parameter change: the last answer that still counts. Nil when nothing was offered yet.
    func step(after change: Change?, isStalled: Bool, canGoLighter: Bool, isAtTop: Bool) -> Step? {
        if let change, isTooSoon(after: change) { return nil }
        if isAtTop { return .swap }
        guard isStalled else { return nil }
        return change?.answer == .lighter || !canGoLighter ? .swap : .lighter
    }

    func isTooSoon(after change: Change) -> Bool { change.blocksAgo < blocksToWait(after: change) }

    /// A no only has to wait. Then the change before it decides again.
    func lastChange(of exercise: Exercise.ID, in answers: BlockAnswers, nextStage: Int) -> Change? {
        func change(where matches: (BlockAnswers.Answer) -> Bool) -> Change? {
            answers.last(for: exercise, where: matches).map {
                Change(answer: $0.answer, blocksAgo: nextStage - $0.stage, timesDeclined: $0.timesDeclined)
            }
        }
        let declined = change { $0 == .declined }
        if let declined, isTooSoon(after: declined) { return declined }
        return change { $0 != .declined }
    }

    private func blocksToWait(after change: Change) -> Int {
        switch change.answer {
        case .lighter: stall.blocksAfterLighter
        case .swap: stall.blocksAfterSwap
        case .declined: stall.blocksAfterDeclined.wait(afterDeclining: change.timesDeclined)
        }
    }
}
