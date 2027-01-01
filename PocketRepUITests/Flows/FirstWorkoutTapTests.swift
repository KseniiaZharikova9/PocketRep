import XCTest

/// A whole first workout with the walk before and after it.
@MainActor
final class FirstWorkoutTapTests: XCTestCase {
    /// The walks of the made-up user, who is not a beginner.
    private static let walkMinutes = 10
    private static let walkSpeedKmh = 5.0

    func testFirstWorkoutInEnglish() throws { try firstWorkout(.english) }
    func testFirstWorkoutInRussian() throws { try firstWorkout(.russian) }

    private func firstWorkout(_ language: AppLanguage) throws {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 0), workout = WorkoutScreen(app: app),
            locale = language.locale
        let walk = LocalizedStringResource.walkBeforeLine(
            minutes: Units.minutes(Self.walkMinutes, locale: locale), speed: Units.speed(Self.walkSpeedKmh, locale: locale))
        try app.expect(walk)
        app.photo("1-today")
        PlanScreens(app: app).openDay(week: 1, day: 1)
        try app.expect(walk)
        app.photo("2-day")
        app.tap(.startWorkout)

        app.wait(for: .walkDone)
        XCTAssertFalse(app.exists(.setDone))
        app.photo("3-walk")
        app.tap(.startWalk)
        app.wait(for: .walkTimer)
        app.photo("4-timer")
        app.tap(.walkDone)
        try app.expect(.progressionStartOneDumbbell(weight: CatalogText.anyText))
        app.photo("5-exercise")

        workout.doAllSets()
        XCTAssertFalse(app.exists(.finishWorkout))
        app.photo("6-after")
        app.tap(.skipWalk)
        app.tapInFront(.finishWorkout)
        app.photo("7-summary")
        app.tap(.summaryDetails)
        try app.expect(.walkAfterSkipped)
        try app.expect(walk)
        app.photo("8-all-sets")
    }
}
