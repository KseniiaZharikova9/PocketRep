import Foundation
import SwiftData
import Testing
@testable import PocketRep

/// A user with a real database and a clock the test can move.
@MainActor
final class TrainingScenario {
    private(set) var date = Date(timeIntervalSince1970: 1_000_000)
    let store: TrainingStore
    let alerts = FakeRestAlerts()
    private(set) var workoutCoordinator: WorkoutCoordinator!

    init(
        repository: any TrainingRepository, plan: TrainingPlan? = nil, editor: TrainingPlanEditor? = nil,
        logger: any AppLogger = .test, activity: FakeWorkoutActivity? = nil,
        predict: @escaping PersonalPredictor.Predict = { _, _, _ in .none }
    ) async throws {
        store = TrainingStore(
            plan: try plan ?? .sample(), repository: repository, editor: try editor ?? TrainingPlanEditor(rules: try .test()),
            logger: logger, predict: predict)
        workoutCoordinator = WorkoutCoordinator(
            store: store, workoutBuilder: try .test(), alerts: alerts, activity: activity,
            now: { [unowned self] in date })
        await store.load()
    }

    func wait(_ seconds: TimeInterval) { date += seconds }

    func open(_ day: Int? = nil) throws -> WorkoutViewModel {
        workoutCoordinator.active = nil
        workoutCoordinator.open(try #require(day.map { id in store.plan.schedule.days.first { $0.id == id } } ?? store.progress.nextDay))
        return try #require(workoutCoordinator.active)
    }

    /// The first exercise of a day with a weight the app suggests itself.
    func openDumbbells(_ day: Int? = nil) throws -> WorkoutViewModel {
        let catalog = try ExerciseCatalog.test()
        let first = store.plan.schedule.days.first { $0.exercises.contains { catalog[$0.exerciseID]?.load == .dumbbells } }
        let workout = try open(day ?? first?.id)
        workout.show(try #require(workout.entries.firstIndex { $0.exercise.load == .dumbbells }))
        return workout
    }

    /// Does every set of the next workout as suggested.
    /// - Parameters:
    ///   - spare: the answer after every middle set. Nil leaves the question open.
    ///   - platesUp: how often the weight goes up where the user has to read it from the machine.
    @discardableResult func train(spare: RepsInReserveAnswer? = nil, platesUp: Int = 0) async throws -> WorkoutViewModel {
        let workout = try open()
        repeat {
            while let set = workout.currentSet {
                if set.weightKg == nil, workout.current?.exercise.usesWeight == true {
                    for _ in 0..<platesUp { workout.changeWeight(up: true) }
                }
                workout.completeSet()
                if let spare, workout.asksRepsInReserve, workout.repsInReserveAnswer == nil { workout.answer(spare) }
            }
            workout.goToNext()
        } while workout.current?.isDone == false
        wait(3000)
        await workout.finish()
        wait(3 * 86_400)
        return workout
    }
}
