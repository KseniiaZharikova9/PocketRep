import Foundation

/// Shows the workout on the Lock Screen and in the Dynamic Island.
@MainActor
protocol WorkoutActivityPresenting {
    /// The language of the texts.
    var locale: Locale { get }
    /// For a workout that was just opened. Only possible while the app is in front.
    func begin(_ workout: WorkoutViewModel)
    /// Changes nothing when the user removed the workout from the Lock Screen.
    func update(_ workout: WorkoutViewModel)
    /// Says that the workout is saved, and goes away after a while.
    func finish(_ workout: WorkoutViewModel)
    /// Goes away at once.
    func end()
    /// Returns when everything asked for is on the screen.
    func finishUpdating() async
}
