import XCTest

/// Changes the language while the app is open. Every screen follows at once, and the user stays where they were.
@MainActor
final class LanguageTapTests: XCTestCase {
    func testEnglishToRussian() throws { try changeEverywhere(from: .english, to: .russian) }
    func testRussianToEnglish() throws { try changeEverywhere(from: .russian, to: .english) }

    private func changeEverywhere(from old: AppLanguage, to new: AppLanguage) throws {
        let app = SampleApp(self, language: old, days: 3, finishedWorkouts: 4), plan = PlanScreens(app: app)
        // One wrong text should not hide the others.
        continueAfterFailure = true
        plan.openWeeks()
        plan.openDay(week: 3, day: 2)
        app.open(.history)
        plan.openLastWorkoutOfHistory()
        app.open(.today)
        try app.expectNoForeignText("today-before-screen")

        try app.change(to: new)
        try app.expectTitle(.tabToday)
        app.photo("today")
        try app.expectNoForeignText("today-screen")

        app.open(.plan)
        try plan.expectDay(week: 3, day: 2)
        app.photo("day")
        try app.expectNoForeignTextToTheEnd("day-screen")
        app.back()
        try app.expectTitle(.planAllWeeks)
        try app.expectNoForeignText("all-weeks-screen")
        app.back()
        try app.expectTitle(.tabPlan)
        try app.expectNoForeignText("plan-screen")

        app.open(.history)
        try app.expectNoForeignText("finished-workout-screen")
        app.back()
        try app.expectTitle(.tabHistory)
        try app.expectNoForeignText("history-screen")
    }

    func testTheRunningWorkoutFollows() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 0)
        continueAfterFailure = true
        PlanScreens(app: app).openDay(week: 1, day: 1)
        app.tap(.startWorkout)
        app.tap(.skipWalk)
        app.tap(.setDone)
        app.leaveWorkoutOpen()
        app.back()

        try app.change(to: .russian)
        try app.expectNoForeignText("today-with-a-workout-screen")
        app.tap(.resumeWorkout)
        app.wait(for: .closeWorkout)
        app.photo("workout")
        try app.expectNoForeignText("workout-screen")
    }

    func testTheFirstScreensFollow() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 4)
        continueAfterFailure = true
        app.open(.plan)
        app.tapInFront(.startOver)
        app.tapInFront(.confirmStartOver)
        app.wait(for: .begin)
        try app.change(to: .russian)
        try app.expectNoForeignText("welcome-screen")
        app.tap(.begin)
        app.wait(for: .nextStep)
        try app.expectNoForeignText("first-question-screen")
        app.back()
        try app.change(to: .english)
        try app.expectNoForeignText("welcome-again-screen")
    }
}
