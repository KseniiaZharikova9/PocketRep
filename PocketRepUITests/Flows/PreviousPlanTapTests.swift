import XCTest

/// Starts over and brings the plan back.
@MainActor
final class PreviousPlanTapTests: XCTestCase {
    func testStartOverAndBringBackInEnglish() throws { try startOverAndBringBack(.english) }
    func testStartOverAndBringBackInRussian() throws { try startOverAndBringBack(.russian) }

    private func startOverAndBringBack(_ language: AppLanguage) throws {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 4), plan = PlanScreens(app: app)
        plan.expectNextDay(week: 2, day: 2)

        // Straight back from the first screen.
        app.startOver()
        app.wait(for: .begin)
        app.photo("welcome")
        app.tap(.bringBack)
        plan.expectNextDay(week: 2, day: 2)

        // Back from the new plan, and forth again.
        app.startOver()
        app.tap(.begin)
        try app.expect(.onboardingAge)
        app.photo("about-you")
        Questions(app: app).answerAll()
        plan.expectNextDay(week: 1, day: 1)
        bringBack(app)
        plan.expectNextDay(week: 2, day: 2)
        app.photo("back")
        bringBack(app)
        plan.expectNextDay(week: 1, day: 1)
    }

    private func bringBack(_ app: SampleApp) {
        app.open(.plan)
        app.tap(.bringBack)
    }
}
