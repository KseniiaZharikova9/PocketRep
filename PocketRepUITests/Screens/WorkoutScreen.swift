import XCTest

/// A running workout with its walks.
@MainActor
struct WorkoutScreen {
    private static let mostTaps = 80
    private static let usualAnswer = "twoToThree"
    static let firstSetAnswers = ["zeroToOne", "twoToThree", "fourToFive", "sixOrMore"].map(ElementID.firstSetAnswer)

    let app: SampleApp

    /// The warm-up and the first working set of the first exercise. Then the rest runs, and the question is open.
    func doFirstSets() {
        PlanScreens(app: app).openDay(week: 1, day: 1)
        for step in [ElementID.startWorkout, .walkDone, .setDone, .skipRest] { app.tap(step) }
        app.tapLow(.setDone)
        app.wait(for: Self.firstSetAnswers[0])
    }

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
