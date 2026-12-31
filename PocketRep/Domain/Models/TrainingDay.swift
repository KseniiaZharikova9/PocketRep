import Foundation

enum DayFocus: String, Codable, Sendable { case fullBody, upperBody, lowerBody }

struct TrainingDay: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let focus: DayFocus
    let exercises: [PlannedExercise]
    /// Only in a workout. The plan itself has none.
    var walks: Walks?
    /// Small exercises the day has no time for. Nil when there are none.
    var leftOutForTime: [PlannedExercise]?

    func with(_ exercises: [PlannedExercise]) -> TrainingDay {
        TrainingDay(id: id, focus: focus, exercises: exercises, walks: walks, leftOutForTime: leftOutForTime)
    }
}

extension TrainingDay {
    /// Working time, rest, the warm-up sets, the way to the next machine and the walks.
    var estimatedMinutes: Int { (walks?.minutes ?? 0) + workSeconds / TimeConstants.secondsPerMinute }

    /// The walks count.
    func fits(minutes: Int) -> Bool {
        (walks?.minutes ?? 0) * TimeConstants.secondsPerMinute + workSeconds <= minutes * TimeConstants.secondsPerMinute
    }

    private var workSeconds: Int {
        let warmUpAndChange =
            WorkoutConstants.estimatedSecondsPerSet + WorkoutConstants.restAfterWarmUpInSeconds
            + WorkoutConstants.estimatedSecondsToChangeExercise
        return exercises.reduce(0) { seconds, exercise in
            seconds + warmUpAndChange + exercise.sets * (exercise.restSeconds + WorkoutConstants.estimatedSecondsPerSet)
        }
    }
}
