import Foundation
import SwiftData
import Testing
@testable import PocketRep

struct SavedDataTests {
    /// A plan exactly as the version with the general health goal saved it.
    private func oldPlan() throws -> Data {
        var plan = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(try TrainingPlan.sample())) as? [String: Any])
        for key in ["block", "blockAnswers"] { #expect(plan.removeValue(forKey: key) != nil) }
        var profile = try #require(plan["profile"] as? [String: Any])
        profile["goal"] = "health"
        plan["profile"] = profile
        return try JSONSerialization.data(withJSONObject: plan)
    }

    /// A workout exactly as the first version with workouts saved it.
    private let oldWorkout = Data(
        #"{"dayID":1,"startedAt":100,"finishedAt":200,"exercises":[{"exerciseID":"goblet-squat","sets":[{"count":8,"weightKg":7}]}]}"#.utf8)

    /// Builds up to 30 December 2026 could save a health question that is gone now. It must not lock anything.
    @Test func aProfileWithTheOldHealthAnswerOpensAndTrains() async throws {
        let plan = try TrainingPlan.sample()
        let new = String(decoding: try JSONEncoder().encode(plan), as: UTF8.self)
        let old = new.replacing("\"goal\":\"technique\"", with: "\"goal\":\"technique\",\"needsMedicalClearance\":true")
        #expect(old != new)
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: folder.appending(path: "old.store"))
        do {
            let context = ModelContext(try ModelContainer.training(configuration))
            context.insert(StoredProgram(createdAt: .now, payload: Data(old.utf8)))
            try context.save()
        }
        let opened = try #require(try await SwiftDataTrainingRepository(modelContainer: try .training(configuration)).load())
        #expect(opened == plan)
        #expect(try TrainingPlanBuilder(rules: .test()).makeSchedule(for: opened.profile).days.count == opened.profile.daysPerWeek)
        try FileManager.default.removeItem(at: folder)
    }

    /// Everything that came with the questions of a new block is missing in older databases.
    @Test func aPlanFromBeforeTheNewBlockScreenOpensAndGoesOn() async throws {
        let editor = TrainingPlanEditor(rules: try .test()), now = Date(timeIntervalSince1970: 1_800_000_000)
        let start = try TrainingPlan.sample(UserProfile(age: 40)), workout = try JSONDecoder().decode(WorkoutLog.self, from: oldWorkout)
        let changed = try #require(editor.changing([.leaveOut("goblet-squat")], in: start, history: [], on: now))
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(changed)) as? [String: Any])
        #expect(json.removeValue(forKey: "blockAnswers") != nil)
        var changes = try #require(json["changes"] as? [[String: Any]]), before = try #require(changes[0]["before"] as? [String: Any])
        for key in ["blockAnswers", "emptyBarAnswers"] { #expect(before.removeValue(forKey: key) != nil) }
        changes[0]["before"] = before
        json["changes"] = changes
        let old = try JSONSerialization.data(withJSONObject: json)

        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: folder.appending(path: "old.store"))
        do {
            let context = ModelContext(try ModelContainer.training(configuration))
            context.insert(StoredProgram(createdAt: .now, payload: old))
            try context.save()
        }
        let repository = SwiftDataTrainingRepository(modelContainer: try .training(configuration))
        let opened = try #require(try await repository.load())
        #expect(opened.profile == changed.profile && opened.profile.birthYear == nil && opened.blockAnswers == BlockAnswers())
        #expect(editor.undoing(in: opened).schedule == start.schedule)
        // The first workout was in 2001, so somebody of 40 was born in 1961.
        #expect(opened.birthYear(history: [workout], now: now) == 1961)
        let next = editor.startingNextBlock(opened, with: .nothing, history: [workout], on: now)
        #expect(next.profile.age == 66 && next.profile.birthYear == 1961)
        try await repository.save(next)
        #expect(try await repository.load() == next)
        try FileManager.default.removeItem(at: folder)
    }

    @Test func unknownGoalsAreAnError() {
        #expect(throws: DecodingError.self) { try JSONDecoder().decode([Goal].self, from: Data(#"["other"]"#.utf8)) }
    }

    /// Both versions that were installed before. Their data must open in the current one.
    @Test(arguments: [false, true])
    func databasesOfEarlierVersionsOpen(hasWorkouts: Bool) async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: folder.appending(path: "old.store"))
        do {
            // As those builds opened it: without a version and without a migration plan.
            let container =
                hasWorkouts
                ? try ModelContainer(for: StoredProgram.self, StoredWorkout.self, configurations: configuration)
                : try ModelContainer(for: StoredProgram.self, configurations: configuration)
            let context = ModelContext(container)
            context.insert(StoredProgram(createdAt: .now, payload: try oldPlan()))
            if hasWorkouts {
                context.insert(StoredWorkout(finishedAt: Date(timeIntervalSinceReferenceDate: 200), dayID: 1, payload: oldWorkout))
            }
            try context.save()
        }
        let repository = SwiftDataTrainingRepository(modelContainer: try .training(configuration))
        let plan = try #require(try await repository.load())
        #expect(plan == (try TrainingPlan.sample()))
        let workouts = try await repository.workouts()
        #expect(workouts.count == (hasWorkouts ? 1 : 0))
        #expect(BlockProgress(plan: plan, workouts: workouts).nextDay?.id == (hasWorkouts ? 2 : 1))
        if var workout = workouts.first {
            workout.effort = .easy
            try await repository.update(workout)
            #expect(try await repository.workouts() == [workout])
        }
        try FileManager.default.removeItem(at: folder)
    }

    @Test func aNewProgramKeepsTheHistoryAndGetsANewBlock() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let workout = try JSONDecoder().decode(WorkoutLog.self, from: oldWorkout)
        try await repository.finish(workout)
        let model = await AppCoordinator(openStore: { repository }, canRun: { _, _ in true }, logger: .test)
        await model.start()
        await model.accept(try TrainingPlan.sample())
        await model.startOver()
        #expect(try await repository.workouts() == [workout])
        await model.accept(try TrainingPlan.sample())
        #expect(try await repository.load()?.block == 2)
    }
}
