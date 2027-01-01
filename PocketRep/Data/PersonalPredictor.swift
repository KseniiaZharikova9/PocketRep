import Foundation
import Observation

/// Asks the small model about the next weights. Until it has answered, the rules decide alone.
@MainActor
@Observable
final class PersonalPredictor {
    typealias Predict = @Sendable (TrainingPlan, [WorkoutLog], Date) async -> PersonalPredictions

    private(set) var predictions = PersonalPredictions.none
    private let predict: Predict
    private var prediction: Task<Void, Never>?

    init(predict: @escaping Predict) { self.predict = predict }

    /// The model reads the whole log, so it runs away from the main actor. Only the answer to the latest question is kept.
    func refresh(plan: TrainingPlan, workouts: [WorkoutLog], now: Date) {
        prediction?.cancel()
        prediction = Task {
            let result = await predict(plan, workouts, now)
            if !Task.isCancelled { predictions = result }
        }
    }

    func forgetAnswers() { predictions = predictions.withoutAnswers }

    func finish() async { await prediction?.value }
}
