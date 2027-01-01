import XCTest

/// The question about diagnostics and the switch in Plan. Nothing is sent from here.
@MainActor
final class DiagnosticsTapTests: XCTestCase {
    func testAYesCanBeTakenBack() throws { try answer(.allowDiagnostics, isOn: true, .english) }
    func testANoCanBeChanged() throws { try answer(.declineDiagnostics, isOn: false, .russian) }

    private func answer(_ answer: ElementID, isOn: Bool, _ language: AppLanguage) throws {
        let app = SampleApp(self, language: language, days: 3, finishedWorkouts: 0, asksAboutDiagnostics: true)
        try app.expectTitle(.diagnosticsTitle)
        try app.expectNoForeignText("question")
        app.photo("diagnostics-question")
        app.tapInFront(answer)
        app.waitUntilGone(answer)
        app.open(.plan)
        app.tap(.privacy)
        try app.expectTitle(.privacyTitle)
        try app.expectNoForeignText("privacy")
        XCTAssertEqual(app.isOn(.diagnosticsSwitch), isOn)
        app.photo("privacy")
        app.flip(.diagnosticsSwitch)
        XCTAssertEqual(app.isOn(.diagnosticsSwitch), !isOn)
    }

    func testABuildWithoutAnAddressDoesNotAsk() throws {
        let app = SampleApp(self, language: .english, days: 3, finishedWorkouts: 0)
        XCTAssertFalse(app.appears(.allowDiagnostics))
        app.open(.plan)
        app.tap(.privacy)
        try app.expect(.privacyNothingSent)
        XCTAssertFalse(app.element(.diagnosticsSwitch).exists)
    }
}
