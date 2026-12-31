import Foundation
import SwiftUI

/// A short silent clip that shows how an exercise is done.
struct ExerciseDemo: Hashable, Sendable {
    let video: URL
}

/// Finds the demo of an exercise by its catalog ID.
protocol ExerciseDemoProviding: Sendable {
    func demo(for id: Exercise.ID) -> ExerciseDemo?
}

extension EnvironmentValues {
    @Entry var exerciseDemos: any ExerciseDemoProviding = BundledExerciseDemos()
}
