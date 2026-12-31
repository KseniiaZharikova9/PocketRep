import XCTest

/// The questions of Adjust, their answers and the preview.
@MainActor
struct AdjustSheet {
    enum Ending { case apply, leave }

    let app: SampleApp

    /// From Today through the questions to the answer.
    func choose(_ topic: AdjustTopic, _ path: ElementID...) {
        app.tap(.adjust)
        app.tap(.adjustTopic(topic))
        path.forEach(app.tap)
    }

    /// Every answer ends in a change to apply or in a message to close. None is a dead end.
    func finish(_ ending: Ending) {
        if app.appears(.applyChange) {
            app.tapInFront(ending == .apply ? .applyChange : .cancelChange)
        } else {
            XCTAssertEqual(ending, .leave)
            XCTAssertFalse(app.readableTexts.isEmpty)
            app.tapInFront(.closeAnswer)
        }
        app.waitUntilGone(.applyChange)
        app.waitUntilGone(.closeAnswer)
        app.wait(for: .adjust)
    }
}
