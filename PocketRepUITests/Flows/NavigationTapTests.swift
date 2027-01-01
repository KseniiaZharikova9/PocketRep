import XCTest

/// Taps through the app like a user.
@MainActor
final class NavigationTapTests: XCTestCase {
    private static let weeks = 1...6

    // MARK: Every week and every day

    func testTwoDays() throws { try walk(days: 2, done: 3, .english) }
    func testThreeDays() throws { try walk(days: 3, done: 4, .russian) }
    func testFourDays() throws { try walk(days: 4, done: 0, .english) }
    func testFiveDays() throws { try walk(days: 5, done: 27, .russian) }

    /// Opens every day of all six weeks from the list and checks that each one is a screen of its own.
    private func walk(days: Int, done: Int, _ language: AppLanguage) throws {
        let app = SampleApp(self, language: language, days: days, finishedWorkouts: done), plan = PlanScreens(app: app)
        plan.openWeeks()
        for week in Self.weeks {
            var contents: Set<Set<String>> = []
            for day in 1...days {
                let index = (week - 1) * days + day - 1
                plan.openDay(week: week, day: day)
                try plan.expectDay(week: week, day: day)
                try checkDay(app, isDone: index < done, isLater: week > done / days + 1, isLighter: week == Self.weeks.upperBound)
                if day == days { app.photo("\(days)-\(week)") }
                contents.insert(try app.textsToTheEnd())
                app.back()
                try app.expectTitle(.planAllWeeks)
            }
            XCTAssertEqual(contents.count, days, "week \(week)")
        }
        app.back()
        try app.expectTitle(.tabPlan)
    }

    /// A finished day can be corrected, the next ones can be started, and later ones only read.
    private func checkDay(_ app: SampleApp, isDone: Bool, isLater: Bool, isLighter: Bool) throws {
        if isDone { app.wait(for: .editWorkout) } else { XCTAssertFalse(app.exists(.editWorkout)) }
        XCTAssertEqual(try app.shows(.dayLaterAdvice), isLater)
        XCTAssertEqual(app.exists(.startWorkout), !isDone && !isLater)
        if !isDone { XCTAssertEqual(try app.shows(.planLighterWeek), isLighter) }
    }

    // MARK: Back and tabs

    func testTabsKeepTheirPlaceAndGoBackToTheStart() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 4), plan = PlanScreens(app: app)
        plan.openWeeks()
        plan.openDay(week: 3, day: 2)
        try plan.expectDay(week: 3, day: 2)
        app.open(.today)
        plan.openDay(week: 2, day: 3)
        try plan.expectDay(week: 2, day: 3)
        app.open(.history)
        app.open(.plan)
        try plan.expectDay(week: 3, day: 2)
        app.back()
        try app.expectTitle(.planAllWeeks)
        app.back()
        try app.expectTitle(.tabPlan)
        app.tap(.allWeeks)
        plan.openDay(week: 1, day: 1)
        try plan.expectDay(week: 1, day: 1)
        app.open(.plan)
        try app.expectTitle(.tabPlan)
        app.open(.today)
        try plan.expectDay(week: 2, day: 3)
        app.open(.today)
        try app.expectTitle(.tabToday)
    }

    // MARK: Other links

    func testTheDaysAndSourcesOpenTheirOwnScreen() throws {
        let days = 1...3
        let app = SampleApp(self, language: .english, days: days.count, finishedWorkouts: 4), plan = PlanScreens(app: app)
        for day in days {
            plan.openDay(week: 2, day: day)
            try plan.expectDay(week: 2, day: day)
            app.back()
            try app.expectTitle(.tabToday)
        }
        app.tap(.todayExercises)
        try plan.expectDay(week: 2, day: 2)
        app.back()
        try app.expectTitle(.tabToday)
        app.openSettings()
        app.photo("settings")
        app.tap(.sources)
        try app.expectTitle(.sourcesTitle)
        app.back()
        try app.expectTitle(.settingsTitle)
        app.tap(.licences)
        try app.expectTitle(.licencesTitle)
        app.photo("licences")
        app.tap(.sentryLicence)
        try app.expectTitle(.licencesSentryTitle)
        app.back()
        app.back()
        try app.expectTitle(.settingsTitle)
    }

    /// Every question has a way back, and the last one leads to the plan settings.
    func testTheQuestionsOfAdjustHaveAWayBack() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 4)
        app.tap(.adjust)
        try app.expectTitle(.adjustTitle)
        for topic in [AdjustTopic.time, .sore, .hurts, .weight, .focus, .swap] {
            app.tap(.adjustTopic(topic))
            try app.expectNoTitle(.adjustTitle)
            app.photo("topic-\(topic)")
            app.back()
            try app.expectTitle(.adjustTitle)
        }
        app.tap(.adjustTopic(.week))
        try app.expectTitle(.planChange)
        try app.reveal(.onboardingAge)
        app.photo("change-plan")
    }

    func testTheHistoryOpensWorkoutsAndExercises() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 4)
        for link in [ElementID.finishedWorkout, .exerciseHistory] {
            app.open(.history)
            try app.expectTitle(.tabHistory)
            if link == .finishedWorkout { PlanScreens(app: app).openLastWorkoutOfHistory() } else { app.tap(link) }
            if link == .finishedWorkout { try PlanScreens(app: app).expectDay(week: 2, day: 1) }
            try app.expectNoTitle(.tabHistory)
            app.photo(link.name)
            app.back()
            try app.expectTitle(.tabHistory)
        }
    }

    /// The workout covers the day, and closing it comes back to the same day.
    func testAWorkoutComesBackToItsDay() throws {
        let app = SampleApp(self, language: .english, days: 2, finishedWorkouts: 0), plan = PlanScreens(app: app)
        plan.openWeeks()
        plan.openDay(week: 1, day: 1)
        app.tap(.startWorkout)
        app.wait(for: .closeWorkout)
        app.photo("workout")
        // Nothing was done yet, so the workout closes without a question.
        app.tapInFront(.closeWorkout)
        try plan.expectDay(week: 1, day: 1)
        app.wait(for: .startWorkout)
        app.back()
        try app.expectTitle(.planAllWeeks)
    }
}
