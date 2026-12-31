import XCTest

/// A running workout with its walks.
@MainActor
struct WorkoutScreen {
    private static let mostTaps = 80
    private static let usualAnswer = "twoToThree"

    let app: SampleApp

    /// Does every set as shown, until the walk after the exercises.
    func doAllSets() {
        let steps: [ElementID] = [.firstSetAnswer(Self.usualAnswer), .setDone, .nextExercise]
        for _ in 0..<Self.mostTaps where !app.exists(.skipWalk) {
            app.tap(steps.first(where: app.exists) ?? .nextExercise)
        }
        app.wait(for: .skipWalk)
    }

    func askToSwap(to exercise: String) {
        app.tap(.openSwap)
        app.tap(.swapChoice(exercise))
    }
}
