import XCTest

/// The question about diagnostics after the first workout, and the switch in the settings. Nothing is sent from here.
@MainActor
final class DiagnosticsTapTests: XCTestCase {
    func testAYesCanBeTakenBack() throws { try answer(.allowDiagnostics, isOn: true, .english) }
    func testANoCanBeChanged() throws { try answer(.declineDiagnostics, isOn: false, .russian) }

    private func answer(_ answer: ElementID, isOn: Bool, _ language: AppLanguage) throws {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 1, asksAboutDiagnostics: true)
        try app.expectTitle(.diagnosticsTitle)
        try app.expectNoForeignText("question")
        app.photo("diagnostics-question")
        app.tapInFront(answer)
        app.waitUntilGone(answer)
        app.openSettings()
        app.tap(.privacy)
        try app.expectTitle(.privacyTitle)
        try app.expectNoForeignText("privacy")
        XCTAssertEqual(app.isOn(.diagnosticsSwitch), isOn)
        app.photo("privacy")
        app.flip(.diagnosticsSwitch)
        XCTAssertEqual(app.isOn(.diagnosticsSwitch), !isOn)
    }

    func testNobodyIsAskedBeforeTheFirstWorkout() {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 0, asksAboutDiagnostics: true)
        XCTAssertFalse(app.appears(.allowDiagnostics))
    }

    func testABuildWithoutAnAddressDoesNotAsk() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 1)
        XCTAssertFalse(app.appears(.allowDiagnostics))
        app.openSettings()
        app.tap(.privacy)
        try app.expect(.privacyNothingSent)
        XCTAssertFalse(app.element(.diagnosticsSwitch).exists)
    }
}
