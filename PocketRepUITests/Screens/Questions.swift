import XCTest

/// The questions of the first start.
@MainActor
struct Questions {
    let app: SampleApp

    /// Answers everything that has no answer yet, until the first workout is in front.
    func answerAll() {
        XCTAssertFalse(app.button(.nextStep).isEnabled)
        app.tap(.sexChoice("female"))
        for row in [ElementID.ageRow, .heightRow, .weightRow] {
            app.tap(row)
            app.tapInFront(.pickerDone)
            app.waitUntilGone(.pickerDone)
        }
        app.photo("questions-answered")
        app.tap(.nextStep)
        app.tap(.goalChoice("muscle"))
        app.tap(.experienceChoice(1))
        app.tap(.nextStep)
        app.tap(.createPlan)
        app.wait(for: .toFirstWorkout)
        app.photo("plan-ready")
        app.tapInFront(.toFirstWorkout)
    }
}
