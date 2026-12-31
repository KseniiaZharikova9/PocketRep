import Foundation

/// Decides what the user is asked at the start of a block.
protocol NewBlockAdvising: Sendable {
    /// - Parameter history: finished workouts, newest first.
    /// - Returns: nil when there is nothing to ask, which is the usual case.
    func offer(for plan: TrainingPlan, history: [WorkoutLog], now: Date) -> NewBlockOffer?
}
