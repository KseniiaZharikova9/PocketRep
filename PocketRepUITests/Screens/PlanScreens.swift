import XCTest

/// The tabs, the weeks of the plan and a day of it.
@MainActor
struct PlanScreens {
    let app: SampleApp

    func openWeeks() {
        app.open(.plan)
        app.tap(.allWeeks)
    }

    func openDay(week: Int, day: Int) { app.tap(.workout(week: week, day: day)) }

    func expectDay(week: Int, day: Int) throws { try app.expectTitle(.dayWeekTitle(week: week, day: day)) }

    func expectNextDay(week: Int, day: Int) { app.wait(for: .workout(week: week, day: day)) }
}
