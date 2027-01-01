import Foundation
import SentrySwift
import Synchronization
import Testing
@testable import PocketRep

/// Runs the real Sentry with a fake network and reads what would leave the phone.
@MainActor
@Suite(.serialized)
struct SentReportsTests {
    /// Answers every request itself and keeps its body.
    private final class CapturingProtocol: URLProtocol {
        static let bodies = Mutex<[Data]>([])

        override static func canInit(with request: URLRequest) -> Bool { true }
        override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func stopLoading() {}

        override func startLoading() {
            if let body = request.httpBody ?? request.httpBodyStream.map(Self.read) { Self.bodies.withLock { $0.append(body) } }
            guard let url = request.url, let answer = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
                return
            }
            client?.urlProtocol(self, didReceive: answer, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data("{}".utf8))
            client?.urlProtocolDidFinishLoading(self)
        }

        private static func read(_ stream: InputStream) -> Data {
            stream.open()
            defer { stream.close() }
            var data = Data(), buffer = [UInt8](repeating: 0, count: 4096)
            while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 { data.append(contentsOf: buffer[..<count]) }
            return data
        }
    }

    private final class BundleWithAddress: Bundle, @unchecked Sendable {
        override func object(forInfoDictionaryKey key: String) -> Any? { "https://key@example.invalid/1" }
    }

    /// Reports are packed with gzip: ten bytes of header, then the content.
    private static let gzipStart = Data([0x1f, 0x8b])
    private static let gzipHeaderLength = 10

    private var sent: String {
        get throws {
            try CapturingProtocol.bodies.withLock { $0 }.map { body in
                guard body.starts(with: Self.gzipStart) else { return String(decoding: body, as: UTF8.self) }
                let content = try (body.dropFirst(Self.gzipHeaderLength) as NSData).decompressed(using: .zlib)
                return String(decoding: content as Data, as: UTF8.self)
            }.joined(separator: "\n")
        }
    }

    private func whatIsSent(_ work: (SentryReporter) -> Void) throws -> String {
        CapturingProtocol.bodies.withLock { $0 = [] }
        let options = try #require(SentryConnection(bundle: BundleWithAddress())).options
        let network = URLSessionConfiguration.ephemeral
        network.protocolClasses = [CapturingProtocol.self]
        options.urlSession = URLSession(configuration: network)
        SentrySDK.start(options: options)
        work(SentryReporter())
        SentrySDK.flush(timeout: 5)
        SentrySDK.close()
        return try sent
    }

    @Test func eventsProblemsAndTimesArriveWithoutPersonalData() throws {
        let text = try whatIsSent { log in
            log.record(TrainingEvent.Kind.adjusted(.hurts(.knee), .applied).appEvent)
            log.record(.workoutFinished)
            log.report(.planNotCreated, cause: PlanError.noSafeExercise(.back))
            log.measure(.creatingPlan, took: .milliseconds(120))
        }
        for name in [
            AppEvent.workoutFinished.name, AppProblem.planNotCreated.name, AppWork.creatingPlan.rawValue, "PlanError.incompleteWeek",
        ] {
            #expect(text.contains(name), "\(name)")
        }
        for secret in ["knee", "noSafeExercise", "device_app_hash", "ip_address", "\"email\"", "\"username\""] {
            #expect(!text.contains(secret), "\(secret)")
        }
        if let folder = ProcessInfo.processInfo.environment["REPORTS_DIR"] {
            try text.write(to: URL(filePath: folder).appending(path: "sent.txt"), atomically: true, encoding: .utf8)
        }
    }

    /// Sentry prepares hangs and crashes on its own queues, never on the main one.
    @Test func aReportFromAnotherThreadLosesItsValues() throws {
        let text = try whatIsSent { _ in
            let isDone = DispatchSemaphore(value: 0)
            DispatchQueue.global().async {
                let event = Event(level: .error)
                event.exceptions = [Exception(value: "Duplicate key: 'bench-press'", type: "Crash")]
                SentrySDK.capture(event: event)
                isDone.signal()
            }
            isDone.wait()
        }
        #expect(text.contains("Duplicate key"))
        #expect(!text.contains("bench-press") && !text.contains("device_app_hash"))
    }

    /// A yes, a no and a yes again while the app stays open.
    @Test func reportsArriveAgainAfterAStop() throws {
        #expect(try whatIsSent { $0.record(.workoutStarted) }.contains(AppEvent.workoutStarted.name))
        CapturingProtocol.bodies.withLock { $0 = [] }
        SentryReporter().record(.workoutDiscarded)
        #expect(try sent.isEmpty)
        let text = try whatIsSent { $0.record(.workoutFinished) }
        #expect(text.contains(AppEvent.workoutFinished.name) && !text.contains(AppEvent.workoutDiscarded.name))
    }

    @Test func nothingArrivesWhileSentryIsStopped() throws {
        CapturingProtocol.bodies.withLock { $0 = [] }
        SentryReporter().record(.workoutFinished)
        SentryReporter().report(.planNotSaved, cause: PlanError.generationFailed)
        #expect(try sent.isEmpty)
    }
}
