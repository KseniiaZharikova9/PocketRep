import Foundation

struct WeekSchedule: Codable, Hashable, Sendable {
    let days: [TrainingDay]

    func weeklySets(for muscle: MuscleGroup, in catalog: ExerciseCatalog) -> Int {
        days.flatMap(\.exercises)
            .filter { catalog[$0.exerciseID]?.muscle == muscle }
            .reduce(0) { $0 + $1.sets }
    }

    func weeklyWorkouts(for muscle: MuscleGroup, in catalog: ExerciseCatalog) -> Int {
        days.count { day in day.exercises.contains { catalog[$0.exerciseID]?.muscle == muscle } }
    }
}
