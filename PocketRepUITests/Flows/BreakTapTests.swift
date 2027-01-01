import XCTest

/// Someone comes back after one and after two weeks without a workout.
@MainActor
final class BreakTapTests: XCTestCase {
    private static let overOneWeek = 8
    private static let overTwoWeeks = 16

    func testAWeekWithoutTraining() throws { try comeBack(after: Self.overOneWeek, .english) }
    func testTwoWeeksWithoutTraining() throws { try comeBack(after: Self.overTwoWeeks, .russian) }

    private func comeBack(after days: Int, _ language: AppLanguage) throws {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 4, daysSinceLastWorkout: days),
            plan = PlanScreens(app: app)
        try app.expect(.breakQuestion(days: days))
        app.photo("break-\(days)-question")
        app.tap(.didNotTrain)
        app.waitUntilGone(.didNotTrain)
        app.photo("break-\(days)-today")
        // The missed workout is simply the next one.
        plan.expectNextDay(week: 2, day: 2)
        plan.openDay(week: 2, day: 2)
        app.photo("break-\(days)-day")
    }

    func testAForgottenWorkoutCanBeLogged() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 4, daysSinceLastWorkout: Self.overOneWeek)
        app.tap(.forgotToLog)
        app.waitUntilGone(.forgotToLog)
        app.photo("break-forgotten")
    }
}
