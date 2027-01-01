import Foundation
import MovementChoice
import Synchronization
import Testing
@testable import PocketRep

/// The start of the app and a new plan can both ask for the model.
struct MovementModelAdapterTests {
    private let exercise = "goblet-squat"

    @Test func callsAtTheSameTimeReadTheFileOnce() async {
        let readings = Mutex(0)
        let adapter = MovementModelAdapter(logger: .test) {
            readings.withLock { $0 += 1 }
            // Long enough for the other calls to arrive.
            Thread.sleep(forTimeInterval: 0.1)
            return try MovementModel()
        }
        await withTaskGroup { group in
            for _ in 0..<8 {
                group.addTask {
                    await adapter.load()
                    #expect(adapter.movement(of: exercise) != nil)
                }
            }
        }
        await adapter.load()
        #expect(readings.withLock { $0 } == 1)
    }

    @Test func aFailedReadingIsTriedAgain() async {
        let logger = RecordingLogger(), readings = Mutex(0)
        let adapter = MovementModelAdapter(logger: logger) {
            let reading = readings.withLock { count in
                count += 1
                return count
            }
            if reading == 1 { throw FakeError() }
            return try MovementModel()
        }
        await adapter.load()
        #expect(adapter.movement(of: exercise) == nil && logger.problems == [.movementModelUnavailable])
        await adapter.load()
        #expect(adapter.movement(of: exercise) != nil && readings.withLock { $0 } == 2 && logger.problems.count == 1)
    }
}
