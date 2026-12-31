import Foundation
import SwiftData

enum SetAsideReason: String, Sendable {
    /// The user started over or went back to another plan. The last one can be brought back.
    case replaced
    /// The app made it again, because it no longer fits this version. The last one is kept.
    case rebuilt
    /// Every one of these is kept.
    case unreadable
}

/// Plans that were set aside. They are never deleted because they cannot be read.
protocol PreviousPlanStoring: Sendable {
    /// Sets the current plan aside and removes the workout in progress. Finished workouts stay.
    func startOver() async throws
    /// Saves a plan the app made again, and sets the one it was made from aside.
    func saveRebuilt(_ plan: TrainingPlan) async throws
    /// Nil when there is none, or when a workout was done since.
    func loadPreviousPlan() async throws -> TrainingPlan?
    /// Swaps the current plan and the earlier one, so this can be undone the same way.
    func bringBackPreviousPlan() async throws -> TrainingPlan
}
