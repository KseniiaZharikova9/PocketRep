import XCTest

/// Taps through the answers of Adjust, applies some of them and looks at what the app says then.
@MainActor
final class AdjustTapTests: XCTestCase {
    private enum ID {
        static let knee = "knee", legs = "legs", upperBody = "upperBody", quads = "quads"
        static let wallSit = "wall-sit", legPress = "leg-press"
    }

    /// The lowest first weight of the leg press, for a protected knee.
    private static let kneeLimitKg = 25.0

    func testEveryAnswerInEnglish() throws { try everyAnswer(.english) }
    func testEveryAnswerInRussian() throws { try everyAnswer(.russian) }

    private func everyAnswer(_ language: AppLanguage) throws {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 4), sheet = AdjustSheet(app: app)
        // The time first. It stays, and the next answers come on top of it.
        sheet.choose(.time, .timeLimit(minutes: 20))
        app.photo("time")
        sheet.finish(.apply)
        try app.expect(.easeShorter)
        let others: [(topic: AdjustTopic, answer: ElementID)] = [
            (.time, .timeLimit(minutes: 45)), (.sore, .soreArea(ID.legs)), (.sore, .soreArea(ID.upperBody)), (.weight, .tooHard),
            (.weight, .tooEasy),
        ]
        for (topic, answer) in others {
            sheet.choose(topic, answer)
            app.photo(answer.name)
            sheet.finish(.leave)
        }
        sheet.choose(.focus, .moreWork(for: ID.quads))
        try app.expect(.changeWeeklySets)
        app.photo("focus")
        sheet.finish(.leave)

        sheet.choose(.hurts, .hurtingArea(ID.knee))
        try app.expect(.changeWhyHurts)
        app.photo("knee")
        sheet.finish(.apply)
    }

    /// Protected knees leave the wall sit. The leg press can be chosen, with a cue of its own.
    func testTheLegPressForSoreKnees() throws {
        let days = 1...3
        let app = SampleApp(self, language: .english, days: days.count, finishedWorkouts: 0), sheet = AdjustSheet(app: app),
            plan = PlanScreens(app: app)
        protectTheKnee(sheet)
        sheet.choose(.swap, .exerciseChoice(ID.wallSit), .exerciseChoice(ID.legPress))
        try app.expect(.adjustCareful)
        app.photo("leg-press")
        sheet.finish(.apply)
        for day in days {
            plan.openDay(week: 1, day: day)
            try plan.expectDay(week: 1, day: day)
            if try app.finds(.Technique.legPressCare) {
                try app.reveal(.Technique.legPressCare)
                app.photo("leg-press-day")
                return
            }
            app.back()
        }
        XCTFail("The leg press is on no day")
    }

    func testThirtyMinutesKeepThreeExercises() throws {
        let app = SampleApp(self, language: .english, days: 2, finishedWorkouts: 3), sheet = AdjustSheet(app: app),
            plan = PlanScreens(app: app)
        sheet.choose(.time, .timeLimit(minutes: 30))
        app.photo("time-30")
        sheet.finish(.apply)
        try app.expect(.easeShorter)
        plan.openDay(week: 2, day: 2)
        try plan.expectDay(week: 2, day: 2)
        app.photo("time-30-day")
    }

    /// Fewer days, more days and the other split say what happens to the week, and that a new block starts.
    func testTheDaysTextInEnglish() throws { try daysText(.english) }
    func testTheDaysTextInRussian() throws { try daysText(.russian) }

    private func daysText(_ language: AppLanguage) throws {
        let any = CatalogText.anyNumber
        let changes: [(from: Int, to: Int, text: LocalizedStringResource)] = [
            (5, 2, .changeFewerDaysLess(before: any, after: any)), (3, 2, .changeFewerDaysLess(before: any, after: any)),
            (3, 5, .changeMoreDaysMore(before: any, after: any)),
        ]
        for (from, days, text) in changes {
            let app = SampleApp(self, language: language, days: from, finishedWorkouts: 4)
            AdjustSheet(app: app).choose(.week)
            for day in 1...days { app.tap(.weekday(day)) }
            try app.reveal(text)
            try app.reveal(.changeNewBlock)
            app.photo("days-\(from)-\(days)")
            app.quit()
        }
    }

    /// The wall sit is the only exercise left for a sore knee. If it hurts too, it can be left out or made easier.
    func testAnExerciseWithoutAnotherOneCanBeLeftOut() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 0), sheet = AdjustSheet(app: app)
        protectTheKnee(sheet)
        for choice in [ElementID.makeEasier, .leaveOut] {
            sheet.choose(.hurts, .oneExerciseHurts, .exerciseChoice(ID.wallSit))
            try app.expect(.adjustNoOtherExercise)
            app.photo("no-other")
            app.tap(choice)
            app.photo(choice.name)
            sheet.finish(.apply)
        }
    }

    /// During a workout the leg press is offered with a question first. "No" keeps the wall sit.
    func testTheKneeQuestionDuringAWorkout() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 0), workout = WorkoutScreen(app: app)
        let limit = Units.weight(Self.kneeLimitKg, locale: app.language.locale)
        protectTheKnee(AdjustSheet(app: app))
        PlanScreens(app: app).openDay(week: 1, day: 1)
        app.tap(.startWorkout)
        app.tap(.skipWalk)
        try app.expect(.Exercises.wallSitName)

        try workout.askToSwap(to: ID.legPress)
        try app.expect(.swapKneeQuestion(weight: limit))
        app.photo("knee-question")
        app.tapInFront(.declineSwap)
        app.tapInFront(.closeSwap)
        try app.expect(.Exercises.wallSitName)

        try workout.askToSwap(to: ID.legPress)
        app.tapInFront(.confirmSwap)
        try app.expect(.Technique.legPressCare)
        app.photo("knee-swapped")
    }

    private func protectTheKnee(_ sheet: AdjustSheet) {
        sheet.choose(.hurts, .hurtingArea(ID.knee))
        sheet.finish(.apply)
    }
}
