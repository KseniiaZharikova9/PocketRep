import XCTest

/// The rest and the question share the panel at the bottom. Every answer has to be in sight without scrolling.
@MainActor
final class RestTapTests: XCTestCase {
    /// The longest rest of the app, so that it is not over before a slow computer has looked at everything.
    private static let restInSeconds = 300
    /// Long enough to scroll to the end of the page first.
    private static let shortRestInSeconds = 60
    private static let lastSet = 3

    func testTheAnswersAreFreeInEnglish() { answersAreFree(.english) }
    func testTheAnswersAreFreeInRussian() { answersAreFree(.russian) }
    func testLargeAnswersAreFree() { answersAreFree(.russian, textSize: .extraExtraExtraLarge) }

    private func answersAreFree(_ language: AppLanguage, textSize: UIContentSizeCategory? = nil) {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 0, restInSeconds: Self.restInSeconds, textSize: textSize)
        WorkoutScreen(app: app).doFirstSets()
        app.waitUntilStill(.skipRest)
        app.photo("rest-\(textSize?.rawValue ?? "usual")")
        let bottom = app.button(.skipRest).frame.maxY
        for answer in WorkoutScreen.firstSetAnswers {
            let button = app.button(answer)
            XCTAssert(button.isHittable && button.frame.minY >= bottom, answer.name)
        }
        app.tapInFront(WorkoutScreen.firstSetAnswers[0])
        app.waitUntilGone(WorkoutScreen.firstSetAnswers[0])
        XCTAssert(app.exists(.skipRest))
    }

    /// The rest ends by itself and leaves the panel. What the user is about to tap must stay where it is.
    func testThePageStaysStillWhenTheRestEnds() {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 0, restInSeconds: Self.shortRestInSeconds)
        WorkoutScreen(app: app).doFirstSets()
        app.scrollToTheEnd(.mark(Self.lastSet))
        let before = app.button(.mark(Self.lastSet)).frame
        XCTAssert(app.exists(.skipRest), "The rest was over too early to look")
        app.waitUntilGone(.skipRest, timeout: TimeInterval(Self.shortRestInSeconds))
        XCTAssert(app.exists(WorkoutScreen.firstSetAnswers[0]))
        XCTAssertEqual(app.button(.mark(Self.lastSet)).frame.minY, before.minY, accuracy: 1)
        app.photo("rest-over")
    }
}
