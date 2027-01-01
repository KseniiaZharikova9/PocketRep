import Foundation
import SwiftData
import Testing
@testable import PocketRep

/// Plans and workouts from before every set had its own weight.
@MainActor
struct SetMigrationTests {
    private static let oldSets = 2

    /// As the version on the phone saved it: two or three equal sets, and no word about the rules for them.
    private func oldPlan(_ profile: UserProfile = UserProfile()) throws -> TrainingPlan {
        var plan = try TrainingPlan.sample(profile)
        // Beginners had six exercises then.
        if profile.experience == .beginner {
            let core = PlannedExercise(exerciseID: "dead-bug", sets: Self.oldSets, target: 8...12, restSeconds: 60, repsInReserve: 3)
            plan.schedule = WeekSchedule(
                days: plan.schedule.days.map { $0.with($0.exercises.filter { $0.exerciseID != core.exerciseID } + [core]) })
        }
        plan.schedule = WeekSchedule(
            days: plan.schedule.days.map { day in
                day.with(
                    day.exercises.map { item in
                        var item = item
                        item.sets = Self.oldSets
                        return item
                    })
            })
        let saved = String(decoding: try JSONEncoder().encode(plan), as: UTF8.self)
        let old = saved.replacing(#/,"setRules":\d+|"setRules":\d+,/#, with: "")
        #expect(old != saved)
        return try JSONDecoder().decode(TrainingPlan.self, from: Data(old.utf8))
    }

    @Test(arguments: [Experience.beginner, .intermediate, .advanced])
    func anOldPlanGetsTheNewSetsOnceAndIsKeptAside(experience: Experience) async throws {
        let container = try ModelContainer.training(ModelConfiguration(isStoredInMemoryOnly: true)),
            repository = SwiftDataTrainingRepository(modelContainer: container)
        let old = try oldPlan(UserProfile(experience: experience))
        #expect(old.setRules == nil)
        try await repository.save(old)
        let done = WorkoutLog(
            position: WorkoutPosition(block: old.block, week: 1, day: 1), startedAt: Date(timeIntervalSince1970: 1),
            finishedAt: Date(timeIntervalSince1970: 2),
            exercises: [ExerciseLog(exerciseID: "leg-press", sets: [SetLog(count: 9, weightKg: 40), SetLog(count: 9, weightKg: 50)])])
        try await repository.finish(done)

        let workoutBuilder = try NextWorkoutBuilder.test()
        let user = try await TrainingScenario(repository: repository, plan: try await repository.load())
        await user.store.finishSaving()
        let plan = user.store.plan
        #expect(plan.setRules == PlanConstants.currentVersionOfSetRules && plan.block == old.block && plan.profile == old.profile)
        // The same exercises on the same days, but no more of them than a beginner's workout has.
        for (new, before) in zip(plan.schedule.days, old.schedule.days) {
            let ids = new.exercises.map(\.exerciseID)
            #expect(
                ids == before.exercises.map(\.exerciseID).filter(ids.contains)
                    && ids.contains("leg-press") == before.exercises.contains { $0.exerciseID == "leg-press" })
            if experience == .beginner {
                #expect(ids.count == workoutBuilder.scheme.mostExercisesOfBeginners)
            } else {
                #expect(ids.count == before.exercises.count)
            }
        }
        #expect(plan.schedule.days.flatMap(\.exercises).allSatisfy { $0.sets == workoutBuilder.scheme.workingSets })
        #expect(user.store.workouts == [done])
        #expect(try await repository.load() == plan)
        // The plan before is kept, but not offered: the new rules would change it at once.
        let kept = try ModelContext(container).fetch(FetchDescriptor<StoredEarlierPlan>())
        #expect(kept.count == 1 && kept.first?.reason == SetAsideReason.rebuilt.rawValue)
        #expect(try JSONDecoder().decode(TrainingPlan.self, from: #require(kept.first).payload) == old)
        // The recorded weight is the middle set.
        let exercise = try #require(workoutBuilder.catalog["leg-press"])
        let item = PlannedExercise(
            exerciseID: exercise.id, sets: workoutBuilder.scheme.workingSets, target: 8...12, restSeconds: 90, repsInReserve: 2)
        let next = workoutBuilder.weightSuggestion(
            for: item, exercise: exercise, plan: plan, history: [done], loadReduction: nil, now: user.date)
        #expect(next.sets.first { $0.role == .middle }?.weightKg == 50)

        let again = try await TrainingScenario(repository: repository, plan: try await repository.load())
        await again.store.finishSaving()
        #expect(again.store.plan == plan)
    }

    /// The second leg day had a machine for the inner thigh.
    @Test func theSecondLegDayGetsACalfRaise() throws {
        let rules = try TrainingRules.test(), editor = TrainingPlanEditor(rules: rules),
            profile = UserProfile(experience: .intermediate, daysPerWeek: 4)
        func trains(_ muscle: MuscleGroup, _ day: TrainingDay) -> Bool {
            day.exercises.contains { rules.catalog[$0.exerciseID]?.muscle == muscle }
        }
        let now = try TrainingPlan.sample(profile), adductors = try #require(rules.catalog.exercises.first { $0.muscle == .adductors })
        let legDays = now.schedule.days.filter { $0.focus == .lowerBody }
        #expect(legDays.count == 2 && legDays.allSatisfy { trains(.calves, $0) && !trains(.adductors, $0) })
        var old = now
        old.setRules = nil
        old.schedule = WeekSchedule(
            days: now.schedule.days.map { day in
                guard day.id == legDays[1].id else { return day }
                return day.with(
                    day.exercises.filter { rules.catalog[$0.exerciseID]?.muscle != .calves } + [editor.prescribed(adductors, in: now)])
            })
        #expect(
            editor.updated(old, keeping: []).schedule.days.filter { $0.focus == .lowerBody }.allSatisfy {
                trains(.calves, $0) && !trains(.adductors, $0) && $0.exercises.count == 6
            })
        // Somebody who asked for it keeps it.
        old.wishes.included = [adductors.id]
        #expect(trains(.adductors, try #require(editor.updated(old, keeping: []).schedule.days.first { $0.id == legDays[1].id })))
    }

    @Test func anOpenWorkoutFromBeforeCanBeFinished() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory(), plan = try TrainingPlan.sample()
        try await repository.save(plan)
        let draft =
            #"{"slot":{"block":1,"week":1,"day":1},"startedAt":100,"index":0,"isWarmedUp":true,"entries":[{"exerciseID":"leg-press","sets":[{"id":1,"count":12,"weightKg":30,"isDone":true},{"id":2,"count":8,"weightKg":30,"isDone":false}]}]}"#
        try await repository.save(try JSONDecoder().decode(WorkoutDraft.self, from: Data(draft.utf8)))
        let user = try await TrainingScenario(repository: repository, plan: plan)
        user.workoutCoordinator.resume()
        let workout = try #require(user.workoutCoordinator.active)
        #expect(workout.current?.doneCount == 1 && workout.current?.sets.count == 2)
        workout.answer(.fourToFive)
        #expect(workout.currentSet?.weightKg == 35)
        workout.completeSet()
        await workout.finish()
        #expect(user.store.workouts.first?.exercises.first?.sets.map(\.weightKg) == [30, 35])
    }
}
