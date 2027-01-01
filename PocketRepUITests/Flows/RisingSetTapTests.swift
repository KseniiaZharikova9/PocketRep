import XCTest

/// A workout of someone who has done the exercises before and had repetitions left.
@MainActor
final class RisingSetTapTests: XCTestCase {
    private static let workoutsOfOneWeek = 3
    private static let repsLeft = 2
    private static let middleSet = 2
    private static let lastSet = 3

    func testTheLastSetIsHeavierWithFewerRepetitions() {
        let app = SampleApp(
            self, language: .english, days: Self.workoutsOfOneWeek, finishedWorkouts: Self.workoutsOfOneWeek, repsInReserve: Self.repsLeft)
        PlanScreens(app: app).openDay(week: 2, day: 1)
        app.photo("1-day")
        app.tap(.startWorkout)
        app.tap(.skipWalk)
        app.wait(for: .set(Self.lastSet))
        let middle = app.numbers(in: .set(Self.middleSet)), last = app.numbers(in: .set(Self.lastSet))
        XCTAssertGreaterThan(last[0], middle[0])
        XCTAssertLessThan(last[1], middle[1])
        app.photo("2-planned")

        // The warm-up, the first and the middle set.
        let workout = WorkoutScreen(app: app)
        for _ in 0..<Self.middleSet { workout.doSet() }
        app.tapInFront(.setDone)
        app.tapInFront(.repsInReserve(Self.repsLeft))
        app.photo("3-answered")
        XCTAssertEqual(app.numbers(in: .set(Self.lastSet)), last)
        app.tapInFront(.skipRest)
        app.tapInFront(.setDone)
        app.wait(for: .nextExercise)
        app.photo("4-done")
    }
}
