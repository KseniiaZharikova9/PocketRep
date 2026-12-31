import Foundation
@testable import PocketRep

/// Keeps what the Lock Screen would show.
@MainActor
final class FakeWorkoutActivity: WorkoutActivityPresenting {
    var locale = AppLanguage.english.locale
    private(set) var shown: WorkoutActivityAttributes.ContentState?
    private(set) var isFinished = false
    private(set) var endCount = 0

    func begin(_ workout: WorkoutViewModel) { update(workout) }
    func update(_ workout: WorkoutViewModel) { shown = WorkoutActivityContent(workout: workout, locale: locale).state }
    func finish(_ workout: WorkoutViewModel) { isFinished = true }
    func end() {
        shown = nil
        endCount += 1
    }
    func finishUpdating() async {}
}
