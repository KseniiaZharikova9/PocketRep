import Foundation
import Testing
@testable import PocketRep

@MainActor
struct SentryConnectionTests {
    /// Stands in for the app with an address in its property list.
    private final class BundleWithAddress: Bundle, @unchecked Sendable {
        override func object(forInfoDictionaryKey key: String) -> Any? { "https://key@example.invalid/1" }
    }

    @Test(arguments: ["https://", "https://https:", "https://example.invalid/1", "https://key@example.invalid", ""])
    func anIncompleteAddressIsNoAddress(address: String) { #expect(!SentryConnection.isComplete(address)) }

    @Test func aCompleteAddressIsAccepted() { #expect(SentryConnection.isComplete("https://key@example.invalid/1")) }

    /// These switches keep names of buttons, pictures and memory out of the reports.
    @Test func everythingThatCouldPickUpPersonalDataIsOff() throws {
        let options = try #require(SentryConnection(bundle: BundleWithAddress())).options
        #expect(
            !options.sendDefaultPii && !options.attachScreenshot && !options.attachViewHierarchy && !options.enableMemoryIntrospection)
        #expect(!options.enableAutoBreadcrumbTracking && !options.reportAccessibilityIdentifier && !options.enableSwizzling)
        #expect(!options.enableNetworkBreadcrumbs && !options.enableCaptureFailedRequests && !options.isTracingEnabled)
        #expect(options.sessionReplay.sessionSampleRate == 0 && options.sessionReplay.onErrorSampleRate == 0)
        #expect(options.enableCrashHandler)
    }

    @Test func crashTextsLoseTheirValues() {
        #expect(CrashText.withoutValues("Duplicate key: 'bench-press'") == "Duplicate key: …")
        #expect(CrashText.withoutValues("Weight 72.5 is not \"valid\"") == "Weight … is not …")
        #expect(CrashText.withoutValues("Index out of range") == "Index out of range")
    }
}
