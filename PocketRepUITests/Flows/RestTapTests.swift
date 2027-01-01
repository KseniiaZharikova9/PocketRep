import XCTest

/// The rest floats above the workout. It must never cover what has to be answered during it.
@MainActor
final class RestTapTests: XCTestCase {
    /// Enough to pull the bright card behind the rest.
    private static let partOfTheCard: CGFloat = 110
    /// The longest rest of the app, so that it is not over before a slow computer has looked at everything.
    private static let restInSeconds = 300

    func testTheAnswersAreFreeInEnglish() { answersAreFree(.english) }
    func testTheAnswersAreFreeInRussian() { answersAreFree(.russian) }
    func testLargeAnswersAreFree() { answersAreFree(.russian, textSize: .extraExtraExtraLarge) }

    private func answersAreFree(_ language: AppLanguage, textSize: UIContentSizeCategory? = nil) {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 0, restInSeconds: Self.restInSeconds, textSize: textSize)
        WorkoutScreen(app: app).doFirstSets()
        app.waitUntilStill(.skipRest)
        app.photo("rest-\(textSize?.rawValue ?? "usual")")
        // Without scrolling by hand.
        let top = app.button(.skipRest).frame.minY
        for answer in WorkoutScreen.firstSetAnswers {
            let button = app.button(answer)
            XCTAssert(button.isHittable && button.frame.maxY < top, answer.name)
        }
        app.drag(by: Self.partOfTheCard)
        app.photo("behind-\(textSize?.rawValue ?? "usual")")
        app.tap(WorkoutScreen.firstSetAnswers[0])
        app.waitUntilGone(WorkoutScreen.firstSetAnswers[0])
        XCTAssert(app.exists(.skipRest))
    }
}
