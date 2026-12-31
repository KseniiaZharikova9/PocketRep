import Foundation
import OSLog
import Observation

/// Problems with workouts that the user is told about in an alert.
enum TrainingStoreError: Error, Equatable, CaseIterable { case unreadable, notSaved, notDeleted }
