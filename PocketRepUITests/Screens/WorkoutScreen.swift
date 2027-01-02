import XCTest

/// A running workout with its walks.
@MainActor
struct WorkoutScreen {
    private static let mostTaps = 120
    private static let usualAnswer = "twoToThree"
    static let firstSetAnswers = ["zeroToOne", "twoToThree", "fourToFive", "sixOrMore"].map(ElementID.firstSetAnswer)

    let app: SampleApp

    /// The warm-up and the first working set of the first exercise. Then the rest runs, and the question is open.
    func doFirstSets() {
        PlanScreens(app: app).openDay(week: 1, day: 1)
        for step in [ElementID.startWorkout, .walkDone] { app.tap(step) }
        doSet()
        app.tap(.setDone)
        app.wait(for: Self.firstSetAnswers[0])
    }

    func doSet() {
        app.tap(.setDone)
        app.tapInFront(.skipRest)
    }

    /// The rest can be over by itself by now.
    func doSetAfterRest() {
        if app.exists(.skipRest) { app.tapInFront(.skipRest) }
        app.tap(.setDone)
    }

    /// Does every set as shown, until the walk after the exercises.
    func doAllSets() {
        let steps: [ElementID] = [.firstSetAnswer(Self.usualAnswer), .setDone, .nextExercise]
        for _ in 0..<Self.mostTaps where !app.exists(.skipWalk) {
            if let step = steps.first(where: app.exists) {
                app.tap(step)
            } else if app.exists(.skipRest) {
                // The question about the middle set is left open. It goes away with the rest.
                app.tapInFront(.skipRest)
            }
        }
        app.wait(for: .skipWalk)
    }

    func askToSwap(to exercise: String) throws {
        app.tapInFront(.workoutMenu)
        try app.tapMenuRow(.swapOpen)
        app.tap(.swapChoice(exercise))
    }
}
