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
        #expect(opened.profile == changed.profile && opened.profile.ageCheckedAt == nil && opened.blockAnswers == BlockAnswers())
        #expect(editor.undoing(in: opened).schedule == start.schedule)
        // The first workout was on 1 January 2001, and now it is January 2027.
        #expect(opened.age(history: [workout], now: now) == 66)
        let next = editor.startingNextBlock(opened, with: .nothing, history: [workout], on: now)
        #expect(next.profile.age == 66 && next.age(history: [], now: now) == 66)
        try await repository.save(next)
        #expect(try await repository.load() == next)
        try FileManager.default.removeItem(at: folder)
    }

    /// The version of 30 December 2026 asked for the year of birth. Nothing is asked again, and nothing is lost.
    @Test func aPlanWithAYearOfBirthOpensWithTheAge() async throws {
        let editor = TrainingPlanEditor(rules: try .test()), calendar = Calendar(identifier: .gregorian)
        let now = try #require(calendar.date(from: DateComponents(year: 2027, month: 6, day: 15)))
        let nextYear = try #require(calendar.date(from: DateComponents(year: 2028, month: 2, day: 1)))
        let changed = try #require(editor.changing([.age(40)], in: try .sample(UserProfile(age: 39)), history: [], on: now))
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(changed)) as? [String: Any])
        var profile = try #require(json["profile"] as? [String: Any]), changes = try #require(json["changes"] as? [[String: Any]])
        #expect(profile.removeValue(forKey: "ageCheckedAt") != nil)
        profile["birthYear"] = 1987
        changes[0]["changes"] = [["birthYear": ["_0": 1987]]]
        (json["profile"], json["changes"]) = (profile, changes)

        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: folder.appending(path: "old.store"))
        do {
            let context = ModelContext(try ModelContainer.training(configuration))
            context.insert(StoredProgram(createdAt: .now, payload: try JSONSerialization.data(withJSONObject: json)))
            let event = Data(#"{"date":0,"kind":{"planChanged":{"_0":[{"birthYear":{"_0":1987}}]}}}"#.utf8)
            context.insert(StoredEvent(date: .now, payload: event))
            try context.save()
        }
        let repository = SwiftDataTrainingRepository(modelContainer: try .training(configuration))
        let opened = try #require(try await repository.load())
        #expect(try await repository.events().map(\.kind) == [.planChanged([.birthYear(1987)])])
        #expect(opened.age(history: [], now: now) == 40 && opened.age(history: [], now: nextYear) == 41)
        #expect(opened.changes.map(\.changes) == [[.birthYear(1987)]] && editor.undoing(in: opened).profile.age == 39)
        #expect(editor.startingNextBlock(opened, with: .nothing, history: [], on: nextYear).profile.age == 41)
        let corrected = try #require(editor.changing([.age(39)], in: opened, history: [], on: now))
        #expect(corrected.age(history: [], now: now) == 39 && corrected.age(history: [], now: nextYear) == 39)
        try await repository.save(corrected)
        #expect(try await repository.load() == corrected)
        try FileManager.default.removeItem(at: folder)
    }

    /// Somebody who enters 29 on the last day of a year is not 30 the next morning.
    @Test func theAgeGrowsAYearAfterItWasEntered() throws {
        let calendar = Calendar(identifier: .gregorian)
        func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
        }
        let entered = try day(2026, 12, 31)
        var profile = UserProfile()
        profile.setAge(29, on: entered)
        func age(_ date: Date) -> Int { profile.age(on: date, countedFrom: date) }
        #expect(try age(day(2027, 1, 1)) == 29 && age(day(2027, 12, 30)) == 29 && age(day(2027, 12, 31)) == 30)
        // A new block in the middle of a year keeps the day on which the age grows.
        let block = try day(2028, 6, 1)
        profile.growOlder(on: block, countedFrom: block)
        #expect(try profile.age == 30 && age(day(2028, 12, 30)) == 30 && age(day(2028, 12, 31)) == 31)
        profile.setAge(PersonalDataLimits.ageInYears.upperBound, on: entered)
        #expect(try age(day(2040, 1, 1)) == PersonalDataLimits.ageInYears.upperBound)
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
