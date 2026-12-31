import XCTest

/// The start of a block: what is offered, what is answered and the way back.
@MainActor
final class NewBlockTapTests: XCTestCase {
    private enum Sample {
        static let days = 3
        static let twoBlocks = 36
        static let assistedPullUp = "assisted-pull-up"
    }

    private func finishedBlock(_ story: SampleStory, _ language: AppLanguage = .english) -> SampleApp {
        SampleApp(self, language: language, days: Sample.days, finishedWorkouts: Sample.twoBlocks, story: story)
    }

    private func expectNewBlock(_ app: SampleApp) { PlanScreens(app: app).expectNextDay(week: 1, day: 1) }

    func testAcceptOneAndKeepOneInEnglish() throws { try acceptOneAndKeepOne(.english) }
    func testAcceptOneAndKeepOneInRussian() throws { try acceptOneAndKeepOne(.russian) }

    private func acceptOneAndKeepOne(_ language: AppLanguage) throws {
        let app = finishedBlock(.standstill, language)
        app.tap(.finishedBlockNext)
        app.wait(for: .startBlock)
        try app.expectNoForeignText("new-block-screen")
        let accept = app.offers(accepts: true), keep = app.offers(accepts: false)
        XCTAssertEqual(accept.count, 2)
        XCTAssertEqual(keep.count, 2)
        app.tap(accept[0])
        app.tap(keep[1])
        XCTAssert(app.isSelected(accept[0]) && app.isSelected(keep[1]))
        XCTAssertFalse(app.isSelected(accept[1]) || app.isSelected(keep[0]))
        app.photo("new-block")
        app.tapInFront(.startBlock)
        expectNewBlock(app)

        // One change, and one tap takes it back.
        try app.reveal(.changeDone)
        app.photo("new-block-started")
        app.tap(.undoChange)
        app.waitUntilGone(.undoChange)
        expectNewBlock(app)
    }

    func testSkipChangesNothing() throws {
        let app = finishedBlock(.standstill)
        app.tap(.finishedBlockNext)
        app.tap(app.offers(accepts: true)[0])
        app.tapInFront(.skipOffers)
        expectNewBlock(app)
        XCTAssertFalse(app.appears(.undoChange))
    }

    func testClosingTheSheetStartsNothing() throws {
        let app = finishedBlock(.standstill)
        app.tap(.finishedBlockNext)
        app.wait(for: .startBlock)
        app.closeSheet(with: .skipOffers)
        app.waitUntilGone(.startBlock)
        // The language menu is behind the sheet. Opened again, the sheet follows.
        try app.change(to: .russian)
        app.tap(.finishedBlockNext)
        app.wait(for: .startBlock)
        try app.expectNoForeignText("new-block-after-the-change-screen")
    }

    func testNextLevelAndBack() throws {
        let app = finishedBlock(.readyForNextLevel)
        app.tap(.finishedBlockNext)
        app.tap(.levelAnswer(accepts: true))
        app.photo("new-block-level")
        app.tapInFront(.startBlock)
        expectNewBlock(app)
        try app.reveal(.changeDone)
        app.tap(.undoChange)
        app.waitUntilGone(.undoChange)
    }

    func testNotYetKeepsTheLevel() throws {
        let app = finishedBlock(.readyForNextLevel, .russian)
        app.tap(.finishedBlockNext)
        app.wait(for: .levelAnswer(accepts: false))
        try app.expectNoForeignText("new-block-level-screen")
        app.tap(.levelAnswer(accepts: false))
        app.tapInFront(.startBlock)
        expectNewBlock(app)
        XCTAssertFalse(app.appears(.undoChange))
    }

    func testWithoutHelpAPullUpIsOffered() throws {
        let app = finishedBlock(.withoutHelp)
        app.tap(.finishedBlockNext)
        app.wait(for: .startBlock)
        try app.reveal(.newBlockHarder)
        app.tap(.offerAnswer(Sample.assistedPullUp, accepts: true))
        app.photo("new-block-pull-up")
        app.tapInFront(.startBlock)
        expectNewBlock(app)
        app.tap(.undoChange)
    }

    func testBodyWeightIsConfirmedWithOneTap() throws {
        let app = finishedBlock(.halfYear, .russian)
        app.wait(for: .sameBodyWeight)
        try app.expectNoForeignText("body-weight-screen")
        app.tap(.sameBodyWeight)
        app.waitUntilGone(.sameBodyWeight)
        XCTAssert(app.exists(.finishedBlockNext))
    }

    func testBodyWeightOpensItsWheel() throws {
        let app = finishedBlock(.halfYear)
        app.tap(.updateBodyWeight)
        try app.expectTitle(.newBlockBodyWeight)
        app.photo("body-weight-wheel")
    }
}
