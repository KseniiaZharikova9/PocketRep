import XCTest

/// What can happen during a workout: an answer that is taken back, a pause, another exercise and an early end.
@MainActor
final class WorkoutChangeTapTests: XCTestCase {
    private static let firstSet = 1
    private static let middleSet = 2
    private static let otherExercise = "leg-press"
    /// The page moves when a rest ends. On a slow computer that could happen right under a tap.
    private static let restInSeconds = 300

    func testTheAnswerAboutTheFirstSetInEnglish() throws { try answerTheFirstSet(.english) }
    func testTheAnswerAboutTheFirstSetInRussian() throws { try answerTheFirstSet(.russian) }

    private func answerTheFirstSet(_ language: AppLanguage) throws {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 0, restInSeconds: Self.restInSeconds)
        WorkoutScreen(app: app).doFirstSets()
        app.tapInFront(.skipRest)
        let planned = app.numbers(in: .set(Self.middleSet))
        // The usual repetitions with a few left do not show that even more weight is possible.
        app.tapInFront(.firstSetAnswer("fourToFive"))
        try app.expect(.repsLeftResultKeep)
        XCTAssertEqual(app.numbers(in: .set(Self.middleSet)), planned)
        app.photo("first-set-kept")

        // Done again after its mark was taken off, the set is asked about again.
        app.tap(.mark(Self.firstSet))
        app.photo("mark-removed")
        app.tapInFront(.setDone)
        app.tapInFront(.firstSetAnswer("zeroToOne"))
        try app.expect(.repsLeftResultLower)
        XCTAssertLessThan(app.numbers(in: .set(Self.middleSet))[0], planned[0])
        app.photo("first-set-lighter")
    }

    func testAPauseAnotherExerciseAndAnEarlyEnd() throws {
        let app = SampleApp(self, language: .russian, days: 3, finishedWorkouts: 0, restInSeconds: Self.restInSeconds),
            workout = WorkoutScreen(app: app)
        workout.doFirstSets()
        app.tapInFront(.pauseWorkout)
        app.photo("paused")
        app.leaveWorkoutOpen()
        app.back()
        app.wait(for: .resumeWorkout)
        app.photo("today-with-a-workout")
        app.tap(.resumeWorkout)
        app.tapInFront(.pauseWorkout)
        app.tapInFront(.firstSetAnswer("twoToThree"))

        // The sets that are left move to the other exercise.
        try workout.askToSwap(to: Self.otherExercise)
        try app.expect(.Exercises.legPressName)
        app.photo("swapped")
        workout.doSetAfterRest()
        app.tapInFront(.workoutMenu)
        app.photo("menu")
        try app.tapMenuRow(.workoutFinish)
        app.photo("finish-early")
        app.tapInFront(.confirmFinishEarly)
        app.wait(for: .closeSummary)
        app.photo("summary")
        app.tapInFront(.closeSummary)
        app.open(.today)
        PlanScreens(app: app).expectNextDay(week: 1, day: 2)
        app.open(.history)
        app.tap(.finishedWorkout)
        app.photo("finished-workout")
    }

    /// The workout is on the Lock Screen, and it goes away when the plan starts over.
    func testTheLockScreenFollowsTheWorkout() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 0, restInSeconds: Self.restInSeconds)
        let exercise = LocalizedStringResource.Exercises.gobletSquatName
        let workout = WorkoutScreen(app: app)
        workout.doFirstSets()
        try app.lookAtTheLockScreen("lock-screen-rest", for: exercise)
        app.tapInFront(.firstSetAnswer("twoToThree"))
        workout.doSetAfterRest()
        try app.lookAtTheLockScreen("lock-screen-next-set", for: exercise)
        app.leaveWorkoutOpen()
        app.startOver()
        app.wait(for: .begin)
        XCTAssertFalse(try app.lookAtTheLockScreen("lock-screen-started-over", for: exercise))
    }
}
