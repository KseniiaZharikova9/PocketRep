import XCTest

/// The questions of the first start.
@MainActor
struct Questions {
    let app: SampleApp

    /// Answers everything that has no answer yet, until the first workout is in front.
    func answerAll() {
        XCTAssertFalse(app.button(.nextStep).isEnabled)
        app.tap(.sexChoice("female"))
        app.tap(.unitChoice("kilograms"))
        for row in [ElementID.ageRow, .heightRow, .weightRow] {
            app.tap(row)
            app.tapInFront(.pickerDone)
            app.waitUntilGone(.pickerDone)
        }
        app.photo("questions-answered")
        app.tap(.nextStep)
        app.tap(.goalChoice("muscle"))
        app.tap(.experienceChoice(1))
        chooseDays()
        app.tap(.createPlan)
        app.wait(for: .toFirstWorkout)
        app.photo("plan-ready")
        app.tapInFront(.toFirstWorkout)
    }

    /// Monday, Wednesday and Friday are chosen. One day is too few, and with four days there is a choice of the split.
    private func chooseDays() {
        let monday = 2, tuesday = 3, wednesday = 4
        for day in [monday, wednesday] { app.tap(.weekday(day)) }
        XCTAssertFalse(app.button(.createPlan).isEnabled)
        app.photo("too-few-days")
        for day in [monday, tuesday, wednesday] { app.tap(.weekday(day)) }
        app.tap(.splitChoice("fullBody"))
        app.photo("training-answered")
    }
}
