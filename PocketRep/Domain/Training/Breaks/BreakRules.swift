import Foundation

/// Breaks are worked out from the dates of finished workouts, so nothing has to be tracked. Whole calendar days count.
struct BreakRules: Sendable {
    /// A break the user can be asked about.
    struct Question: Hashable, Sendable {
        let days: Int
        /// The workout before the break.
        let last: WorkoutLog.ID
        let isLong: Bool
    }

    private struct TrainingBreak {
        let days: Int
        let last: WorkoutLog.ID
        /// Workouts since the break, oldest first.
        let since: [WorkoutLog]
    }

    let numbers: TrainingRuleValues
    var dayCounter: any DayCounting = CalendarDays()

    /// Changed clocks and late evenings make a calendar day differ from 24 hours, but never by this much.
    private static let daysThatClocksCannotAdd = 2

    /// - Parameter history: finished workouts, newest first.
    func loadReduction(plan: TrainingPlan, history: [WorkoutLog], now: Date) -> LoadReduction? {
        let trainingBreaks = trainingBreaks(history, now: now)
        if let current = trainingBreaks.first, current.since.isEmpty, plan.unloggedBreaks.contains(current.last) {
            return LoadReduction(reason: .forgotToLog)
        }
        return trainingBreaks.lazy
            .filter { !plan.unloggedBreaks.contains($0.last) }
            .compactMap { loadReduction(for: $0, age: plan.profile.age, now: now) }
            .min { $0.loadShare < $1.loadShare }
    }

    /// Asked after a week and once more after two. Never before the first workout, and never about shorter breaks.
    func question(plan: TrainingPlan, history: [WorkoutLog], now: Date) -> Question? {
        guard let trainingBreak = trainingBreaks(history, now: now).first, trainingBreak.since.isEmpty,
            !plan.unloggedBreaks.contains(trainingBreak.last),
            let stage = stage(trainingBreak.days, age: plan.profile.age)
        else { return nil }
        let question = Question(days: trainingBreak.days, last: trainingBreak.last, isLong: stage.reason != .weekOff)
        if let asked = plan.answeredBreak, asked.last == trainingBreak.last, asked.isLong || !question.isLong { return nil }
        return question
    }

    /// A break the user said nothing about, or wants to correct, before the first workout back.
    func undoable(plan: TrainingPlan, history: [WorkoutLog], now: Date) -> Question? {
        guard let trainingBreak = trainingBreaks(history, now: now).first, trainingBreak.since.isEmpty,
            !plan.unloggedBreaks.contains(trainingBreak.last)
        else { return nil }
        return Question(days: trainingBreak.days, last: trainingBreak.last, isLong: true)
    }

    /// Weights from before a very long break do not count any more.
    func usable(_ history: [WorkoutLog], plan: TrainingPlan, now: Date) -> [WorkoutLog] {
        let restart = trainingBreaks(history, now: now).first {
            !plan.unloggedBreaks.contains($0.last) && stage($0.days, age: plan.profile.age)?.reason == .halfYearOff
        }
        return restart.map { $0.since.reversed() } ?? history
    }

    /// An exercise that was out of the plan comes back like after a break of the same length. Only its weights are easier.
    func loadReduction(for id: Exercise.ID, daysWithout days: Int, age: Int) -> LoadReduction? {
        guard let stage = stage(days, age: age), stage.reason != .weekOff else { return nil }
        return LoadReduction(reason: stage.reason, loadShare: stage.loadShare, exercise: id)
    }

    /// How many workouts were done since the last break of so many days. Nil without such a break.
    static func workoutsSinceBreak(
        ofDays days: Int, plan: TrainingPlan, history: [WorkoutLog], dayCounter: any DayCounting, now: Date
    ) -> Int? {
        let shortestTime = Double(days - daysThatClocksCannotAdd) * TimeConstants.secondsPerDay
        var next = now
        for (index, workout) in history.enumerated() {
            defer { next = workout.finishedAt }
            guard next.timeIntervalSince(workout.finishedAt) >= shortestTime, !plan.unloggedBreaks.contains(workout.id) else { continue }
            if dayCounter.days(from: workout.finishedAt, to: next) >= days { return index }
        }
        return nil
    }

    private func trainingBreaks(_ history: [WorkoutLog], now: Date) -> [TrainingBreak] {
        guard let shortest = numbers.breaks.map(\.days.lowerBound).min() else { return [] }
        // The calendar is only asked about pauses that can be long enough. Years of workouts have few of them.
        let shortestTime = Double(shortest - Self.daysThatClocksCannotAdd) * TimeConstants.secondsPerDay
        var next = now
        var result: [TrainingBreak] = []
        for (index, workout) in history.enumerated() {
            defer { next = workout.finishedAt }
            guard next.timeIntervalSince(workout.finishedAt) >= shortestTime else { continue }
            let days = dayCounter.days(from: workout.finishedAt, to: next)
            if days >= shortest { result.append(TrainingBreak(days: days, last: workout.id, since: history[..<index].reversed())) }
        }
        return result
    }

    private func loadReduction(for trainingBreak: TrainingBreak, age: Int, now: Date) -> LoadReduction? {
        guard let stage = stage(trainingBreak.days, age: age) else { return nil }
        let weeksBack = trainingBreak.since.first.map { dayCounter.days(from: $0.finishedAt, to: now) / TimeConstants.daysPerWeek } ?? 0
        let done: Double
        switch stage.length {
        case .none: done = trainingBreak.since.isEmpty ? 0 : 1
        case .workouts(let count): done = trainingBreak.since.count < count ? 0 : 1
        case .weeks(let weeks): done = Double(weeksBack) / Double(max(weeks, 1))
        case .partOfBreak(let share, let range):
            let weeks = Int((Double(trainingBreak.days / TimeConstants.daysPerWeek) * share).rounded(.up))
            done = Double(weeksBack) / Double(max(min(max(weeks, range.lowerBound), range.upperBound), 1))
        }
        guard done < 1 else { return nil }
        // Every week brings the workout closer to the plan.
        func grown(_ share: Double) -> Double { share + (1 - share) * done }
        return LoadReduction(
            reason: stage.reason, loadShare: grown(stage.loadShare),
            isEasierWorkout: stage.reason != .weekOff && trainingBreak.since.isEmpty,
            isFullBody: stage.reason != .weekOff && weeksBack == 0)
    }

    /// Older people lose strength faster, so breaks of two weeks and more count as the next longer one.
    private func stage(_ days: Int, age: Int) -> BreakStage? {
        guard let index = numbers.breaks.firstIndex(where: { $0.days.contains(days) }) else { return nil }
        let isOlder = age >= numbers.ageFromWhichBreaksCountAsLonger && numbers.breaks[index].reason != .weekOff
        return numbers.breaks[isOlder ? min(index + 1, numbers.breaks.count - 1) : index]
    }
}
