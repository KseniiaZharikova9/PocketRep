import Foundation
import OSLog
@testable import PocketRep

/// Fails to open a set number of times, then returns the store.
actor FlakyOpener {
    private var failuresLeft: Int
    private let repository: FakeRepository

    init(failures: Int, repository: FakeRepository) {
        failuresLeft = failures
        self.repository = repository
    }

    func open() throws -> any TrainingRepository {
        guard failuresLeft == 0 else {
            failuresLeft -= 1
            throw FakeError()
        }
        return repository
    }
}
