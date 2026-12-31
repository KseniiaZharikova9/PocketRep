import Foundation
import Testing
@testable import PocketRep

/// The plan exactly as the version on the phone saved it, with a finished and an open workout.
@MainActor
struct HomePlanMigrationTests {
    private func item(_ id: String, load: Double? = nil) -> String {
        #"{"exerciseID":"\#(id)","sets":2,"target":[8,12],"restSeconds":75,"repsInReserve":3\#(load.map { #","startingLoadKg":\#($0)"# } ?? "")}"#
    }

    private func oldPlan(_ limits: String = "") throws -> TrainingPlan {
        let ids = ["sit-to-stand", "wall-push-up", "bird-dog", "glute-bridge", "wall-slide", "dead-bug"]
        let days = (1...3).map { #"{"id":\#($0),"focus":"fullBody","exercises":[\#(ids.map { item($0) }.joined(separator: ","))]}"# }
        let profile =
            #"{"age":30,"weightKg":70,"heightCm":170,"sex":"female","goal":"technique","experience":0,"daysPerWeek":3,"equipment":["bodyweight"],"limitations":[\#(limits)],"needsMedicalClearance":false}"#
        return try JSONDecoder().decode(
            TrainingPlan.self, from: Data(#"{"profile":\#(profile),"plan":{"days":[\#(days.joined(separator: ","))]},"block":3}"#.utf8))
    }

    @Test func theHomePlanBecomesAGymPlanAndNothingIsLost() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let old = try oldPlan()
        try await repository.save(old)
        let done = WorkoutLog(
            position: WorkoutPosition(block: 3, week: 1, day: 1), startedAt: Date(timeIntervalSince1970: 1),
            finishedAt: Date(timeIntervalSince1970: 2),
            exercises: [ExerciseLog(exerciseID: "sit-to-stand", sets: [SetLog(count: 9)])])
        try await repository.finish(done)
        let draft =
            #"{"slot":{"block":3,"week":1,"day":2},"startedAt":100,"index":0,"entries":[{"exerciseID":"sit-to-stand","sets":[{"id":1,"count":8,"isDone":true},{"id":2,"count":8,"isDone":false}]},{"exerciseID":"pike-push-up","sets":[{"id":1,"count":8,"isDone":false}],"planned":\#(item("pike-push-up"))}]}"#
        try await repository.save(try JSONDecoder().decode(WorkoutDraft.self, from: Data(draft.utf8)))

        for launch in 1...2 {
            let user = try await TrainingScenario(repository: repository, plan: try await repository.load())
            await user.store.finishSaving()
            let plan = user.store.plan
            #expect(plan.block == 4 && plan.notice == .gymPlan && plan.profile == old.profile, "launch \(launch)")
            let archived = try ExerciseCatalog.test().archivedIDs
            #expect(
                !plan.schedule.days.flatMap(\.exercises).contains { archived.contains($0.exerciseID) || $0.exerciseID == "wall-push-up" })
            #expect(user.store.workouts == [done])
            #expect(user.store.progress.currentWeek == 1 && user.store.progress.nextDay?.id == 1)
            user.workoutCoordinator.resume()
            let open = try #require(user.workoutCoordinator.active)
            #expect(open.entries.map(\.id) == ["sit-to-stand", "pike-push-up"] && open.current?.doneCount == 1)
            for language in AppLanguage.allCases { #expect(try !CatalogText.app(language)(#require(open.current).exercise.name).isEmpty) }
        }
        let user = try await TrainingScenario(repository: repository, plan: try await repository.load())
        await user.store.dismissNotice()
        #expect(try await repository.load()?.notice == nil)
        user.workoutCoordinator.resume()
        await user.workoutCoordinator.active?.finish()
        #expect(try await repository.workouts().count == 2 && user.store.progress.nextDay?.id == 1)
    }

    @Test func protectedAreasSurviveTheMove() async throws {
        let editor = TrainingPlanEditor(rules: try .test())
        let new = editor.updated(try oldPlan(#""knee","shoulder","lowerBack""#), keeping: ["sit-to-stand"])
        #expect(new.notice == .gymPlan)
        #expect(PlanValidator(rules: try .test()).issues(in: new.schedule, for: new.profile).isEmpty)
        #expect(editor.updated(new, keeping: []) == new)
    }
}
