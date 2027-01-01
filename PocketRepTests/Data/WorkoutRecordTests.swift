import Foundation
import SwiftData
import Testing
@testable import PocketRep

@MainActor
struct WorkoutRecordTests {
    @Test func everySetIsStoredWithItsPlanAndTime() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        let workout = try user.openDumbbells()
        let schedule = try #require(user.store.plan.schedule.days.first { $0.id == workout.day.id })
        workout.completeSet()
        let id = try #require(workout.current?.id), planned = try #require(workout.currentSet)
        workout.changeWeight(up: true)
        workout.changeCount(up: true)
        let real = try #require(workout.currentSet)
        user.wait(60)
        workout.completeSet()
        workout.answer(.twoToThree)
        await workout.finish()

        let log = try #require(try await repository.workouts().first), record = try #require(log.record)
        #expect(record.planned == schedule.exercises.map(\.exerciseID) && record.items.count == workout.entries.count)
        #expect(!record.isLoggedLater && record.editedAt == nil)
        let item = try #require(record.items.first { $0.exerciseID == id })
        #expect(
            item.load == .dumbbells && item.machine == 1 && item.firstSetAnswer == .twoToThree && item.target != nil && item.reserve != nil)
        let working = item.sets.filter { $0.kind == .working }
        let first = try #require(working.first)
        #expect(first.plannedWeightKg == planned.weightKg && first.plannedCount == planned.count)
        #expect(first.weightKg == real.weightKg && first.count == real.count && first.weightKg != first.plannedWeightKg)
        #expect(first.outcome == .done && first.doneAt == user.date)
        #expect(item.sets.map(\.role) == [nil, .first, .middle, .last])
        #expect(working.dropFirst().allSatisfy { $0.outcome == .skipped && $0.count == nil && $0.doneAt == nil && $0.plannedCount != nil })
        #expect(record.items.filter { $0.exerciseID != id }.flatMap(\.sets).allSatisfy { $0.outcome == .skipped })
    }

    @Test func aCorrectionKeepsTheNewValueAndIsNoted() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        _ = try await user.train()
        var log = try #require(user.store.workouts.first)
        #expect(await user.store.correct(log))
        #expect(user.store.workouts.first?.record?.editedAt == nil)
        log.exercises[1].sets[0].count += 2
        #expect(await user.store.correct(log))
        let saved = try #require(try await repository.workouts().first), record = try #require(saved.record)
        #expect(record.editedAt != nil && record.items.flatMap(\.sets).count { $0.isEdited == true } == 1)
        let item = try #require(record.items.first { $0.exerciseID == log.exercises[1].exerciseID })
        #expect(item.sets.first { $0.kind == .working }?.count == log.exercises[1].sets[0].count)
        // Every done set of the record is the same as in the history.
        let done: [Int?] = record.items.flatMap(\.sets).filter { $0.kind == .working && $0.outcome == .done }.map(\.count)
        let history: [Int?] = saved.exercises.flatMap(\.sets).map(\.count)
        #expect(done == history)
    }

    @Test func warmUpSetsAreDoneOrSkipped() async throws {
        for isDone in [true, false] {
            let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
            let workout = try user.open(), light = try #require(workout.currentSet)
            #expect(light.isWarmUp)
            if isDone { workout.completeSet() } else { workout.open(1) }
            workout.completeSet()
            // One that was left out is not asked for again.
            #expect(workout.currentSet?.id == 2)
            await workout.finish()
            let sets = try #require(user.store.workouts.first?.record).items[0].sets.filter { $0.kind == .warmUp }
            #expect(sets.map(\.plannedWeightKg) == [light.weightKg] && sets.allSatisfy { $0.outcome == (isDone ? .done : .skipped) })
        }
    }

    @Test func decisionsAreKeptInOrder() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository, plan: try .sample(UserProfile(experience: .intermediate)))
        _ = try await user.train()
        let model = AdjustViewModel(
            store: user.store, workoutBuilder: try .test(), editor: TrainingPlanEditor(rules: try .test()), now: { user.date })
        guard case .propose(let proposal) = model.result(for: .tired) else { Issue.record("no change"); return }
        #expect(await model.apply(.tired, proposal))
        #expect(await user.store.undoChange())
        await user.store.note(.adjusted(.stillIll, .unchanged))
        let workout = try user.open()
        await workout.findSwapOptions()
        let old = try #require(workout.current?.id), new = try #require(workout.swapOptions.first { !$0.needsConfirmation })
        let day = workout.day.id
        await workout.swap(to: new, staysInPlan: true)
        #expect(await workout.discard())
        let kinds = try await repository.events().map(\.kind)
        #expect(
            kinds.prefix(5) == [
                .planChanged([.adjust(.tired)]), .adjusted(.tired, .applied), .changeUndone([.adjust(.tired)]),
                .adjusted(.stillIll, .unchanged), .swapped(from: old, to: new.id, day: day),
            ])
        guard case .workoutDiscarded = kinds.last else { Issue.record("not noted"); return }
        try await repository.startOver()
        #expect(try await repository.events().count == kinds.count)
    }

    /// A database file as the installed version left it.
    @Test func theInstalledDatabaseOpensWithNothingLost() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "old.store")
        let plan = try TrainingPlan.sample()
        let id = try #require(plan.schedule.days.first?.exercises.first?.exerciseID)
        let old =
            #"{"block":1,"week":1,"dayID":1,"startedAt":1,"finishedAt":2,"exercises":[{"exerciseID":"\#(id)","sets":[{"count":9,"weightKg":20}]}],"effort":"right","wasEasy":false}"#
        let draft =
            #"{"slot":{"block":1,"week":1,"day":2},"startedAt":100,"index":0,"entries":[{"exerciseID":"\#(id)","sets":[{"id":1,"count":8,"isDone":true}]}]}"#
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: TrainingSchemaV3.self), configurations: ModelConfiguration(url: url))
            let context = ModelContext(container)
            context.insert(StoredProgram(createdAt: .now, payload: try JSONEncoder().encode(plan)))
            context.insert(StoredWorkout(finishedAt: Date(timeIntervalSinceReferenceDate: 2), dayID: 1, payload: Data(old.utf8)))
            context.insert(StoredDraft(payload: Data(draft.utf8)))
            try context.save()
        }
        let repository = SwiftDataTrainingRepository(modelContainer: try .training(ModelConfiguration(url: url)))
        #expect(try await repository.load() == plan)
        let workout = try #require(try await repository.workouts().first)
        #expect(workout.record == nil && workout.exercises.first?.sets == [SetLog(count: 9, weightKg: 20)] && workout.effort == .right)
        #expect(try await repository.loadDraft()?.allSets.first?.isDone == true)
        #expect(try await repository.events().isEmpty)
        try await repository.add(TrainingEvent(date: .now, kind: .blockStarted(2)))
        #expect(try await repository.events().map(\.kind) == [.blockStarted(2)])
        // Correcting an old workout works without a record.
        #expect(workout.corrected(at: .now) == workout)
    }
}
