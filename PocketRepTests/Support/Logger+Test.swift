import Foundation
import OSLog
@testable import PocketRep

extension Logger {
    static let test = Logger(subsystem: "PocketRepTests", category: "test")
}
