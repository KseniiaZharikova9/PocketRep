import Foundation
import SentrySwift

/// The service that receives the diagnostics.
@MainActor
protocol DiagnosticsConnecting {
    func start()
    func stop()
}

/// Starts and stops Sentry with everything off that could pick up personal data.
struct SentryConnection: DiagnosticsConnecting {
    private static let addressKey = "SentryDSN"
    /// The name Sentry gives to an app that stopped answering.
    private nonisolated static let hang = "AppHang"
    /// Sentry makes this number from the identifier of the iPhone for this developer. A new installation can get the same one.
    private nonisolated static let deviceNumber = (context: "app", key: "device_app_hash")
    private let address: String

    /// Nil in a copy of the project without an address of its own. Such a build never sends anything.
    init?(bundle: Bundle = .main) {
        guard let address = bundle.object(forInfoDictionaryKey: Self.addressKey) as? String, Self.isComplete(address) else { return nil }
        self.address = address
    }

    /// An address has a key before the "@" and a project at the end.
    static func isComplete(_ address: String) -> Bool {
        guard let parts = URLComponents(string: address) else { return false }
        return parts.user?.isEmpty == false && parts.host?.isEmpty == false && parts.path.count > 1
    }

    func start() { SentrySDK.start(options: options) }
    func stop() { SentrySDK.close() }

    var options: Options {
        let options = Options()
        options.dsn = address
        #if DEBUG
            options.environment = "development"
        #else
            options.environment = "production"
        #endif
        // No IP address, no pictures and no content of the memory.
        options.sendDefaultPii = false
        options.attachScreenshot = false
        options.attachViewHierarchy = false
        options.enableMemoryIntrospection = false
        // Buttons are named after answers such as a hurting knee, so taps are never recorded automatically.
        options.enableAutoBreadcrumbTracking = false
        options.reportAccessibilityIdentifier = false
        options.enableSwizzling = false
        // The app has no network traffic of its own.
        options.enableNetworkBreadcrumbs = false
        options.enableCaptureFailedRequests = false
        options.beforeSend = Self.removeValues
        return options
    }

    /// Sentry calls it on a queue of its own, so it must not belong to the main actor.
    private nonisolated static let removeValues: @Sendable (Event) -> Event? = { event in
        // How long the app hung is a fact about the app, so those numbers stay.
        event.exceptions?.filter { $0.mechanism?.type != hang }.forEach { $0.value = $0.value.map(CrashText.withoutValues) }
        event.context?[deviceNumber.context]?[deviceNumber.key] = nil
        return event
    }
}
