import Foundation

/// Clips from Resources/ExerciseDemos, named by exercise ID. The build puts them at the top of the bundle.
struct BundledExerciseDemos: ExerciseDemoProviding {
    var bundle = Bundle.main

    func demo(for id: Exercise.ID) -> ExerciseDemo? {
        bundle.url(forResource: id, withExtension: ResourceNames.exerciseDemoExtension).map(ExerciseDemo.init)
    }
}
