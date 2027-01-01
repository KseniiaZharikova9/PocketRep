import Foundation
import SwiftData
import Testing
@testable import PocketRep

@MainActor
struct WorkoutViewModelTests {
    @Test func theWholeLoopRunsFromTheFirstSetToTheNextBlock() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        try await repository.save(try TrainingPlan.sample())
        let user = try await TrainingScenario(repository: repository)
        #expect(user.store.progress.currentWeek == 1)
        let scheme = try SetScheme.test()

        for week in 1...PlanConstants.weeksInTrainingBlock {
            for day in 1...3 {
                #expect(user.store.progress.currentWeek == week && user.store.progress.nextDay?.id == day)
                #expect(user.store.progress.startsNewWeek == (day == 1 && week > 1))
                let workout = try await user.train()
                #expect(workout.entries.allSatisfy { $0.working.count == scheme.workingSets && $0.sets.first?.isWarmUp == true })
                let next = try #require(workout.summary?.next)
                switch (week, day) {
                case (PlanConstants.weeksInTrainingBlock, 3): #expect(next == .blockDone)
                case (_, 3): #expect({ if case .newWeek(week + 1, _) = next { true } else { false } }())
                default: #expect({ if case .workout(let following) = next { following.id == day + 1 } else { false } }())
                }
            }
        }

        #expect(user.store.progress.currentWeek == nil && user.store.workouts.count == 18)
        await user.store.startNextBlock()
        #expect(user.store.plan.block == 2 && user.store.progress.currentWeek == 1)
        #expect(user.store.workouts.count == 18)
        #expect(try await repository.load()?.block == 2)
        // The new block continues from the results, not from the first estimate.
        #expect(try user.open().current?.weightSuggestion.reason != .firstTime)
    }

    @Test func aClosedAppContinuesWhereItStopped() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        let workout = try user.open()
        for _ in 0..<2 { workout.completeSet() }
        workout.changeWeight(up: true)
        workout.goToNext()
        await user.store.finishSaving()

        let later = try await TrainingScenario(repository: repository)
        #expect(later.workoutCoordinator.action(for: later.store.plan.schedule.days[0]) == .resume)
        #expect(later.workoutCoordinator.action(for: later.store.plan.schedule.days[1]) == .blocked)
        later.workoutCoordinator.resume()
        let resumed = try #require(later.workoutCoordinator.active)
        #expect(resumed.entries.map(\.sets) == workout.entries.map(\.sets) && resumed.index == 1)
        #expect(resumed.restEndsAt == workout.restEndsAt && resumed.startedAt == workout.startedAt)
        await resumed.finish()
        #expect(try await repository.loadDraft() == nil)
        #expect(try await repository.workouts() == later.store.workouts)
        #expect(later.store.workouts.count == 1)
    }

    @Test func restFollowsTheClock() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.open()
        workout.completeSet()
        #expect(workout.restEndsAt == user.date + TimeInterval(WorkoutConstants.restAfterWarmUpInSeconds))
        workout.completeSet()
        let rest = TimeInterval(try #require(workout.current?.planned.restSeconds))
        #expect(workout.restEndsAt == user.date + rest && user.alerts.scheduled == workout.restEndsAt)
        workout.extendRest()
        #expect(workout.restEndsAt == user.date + rest + 30 && user.alerts.scheduled == workout.restEndsAt)
        user.wait(rest + 31)
        #expect(workout.restEndsAt == nil)
        workout.endRest()
        #expect(user.alerts.scheduled == nil)
    }

    @Test func alertsAreAskedAboutOnceAndRefusingChangesNothing() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.open()
        #expect(!workout.asksAboutAlerts)
        workout.completeSet()
        try await Task.sleep(for: .milliseconds(50))
        #expect(workout.asksAboutAlerts)
        workout.asksAboutAlerts = false
        workout.declineAlerts()
        workout.completeSet()
        try await Task.sleep(for: .milliseconds(50))
        #expect(!workout.asksAboutAlerts && !user.alerts.wasAsked && workout.restEndsAt != nil)
        await workout.finish()
        #expect(user.alerts.scheduled == nil && workout.summary != nil)
    }

    @Test func swappingKeepsFinishedSetsAndResumes() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        let workout = try user.open()
        let old = try #require(workout.current)
        for _ in 0..<2 { workout.completeSet() }
        await workout.findSwapOptions()
        let option = try #require(workout.swapOptions.first { !$0.needsConfirmation })
        await workout.swap(to: option, staysInPlan: true)
        #expect(workout.current?.id == option.id && workout.current?.working.count == old.working.count - 1)
        #expect(workout.entries.first?.id == old.id && workout.entries.first?.isDone == true)
        await workout.findSwapOptions()
        #expect(workout.knowsSwapOptions && !workout.swapOptions.contains { $0.id == old.id })
        for _ in 0..<2 { workout.completeSet() }
        await user.store.finishSaving()

        let again = try await TrainingScenario(repository: repository, plan: user.store.plan)
        again.workoutCoordinator.resume()
        #expect(again.workoutCoordinator.active?.entries.map(\.id) == workout.entries.map(\.id))
        await workout.finish()
        #expect(user.store.workouts.first?.exercises.map(\.exerciseID).prefix(2) == [old.id, option.id])
        #expect(user.store.plan.schedule.days[0].exercises.first?.exerciseID == option.id)
    }

    @Test func swapChoicesBelongToTheExerciseInFront() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.open()
        #expect(!workout.knowsSwapOptions && workout.swapOptions.isEmpty)
        await workout.findSwapOptions()
        let first = workout.swapOptions.map(\.id), question = workout.swapQuestion
        #expect(workout.knowsSwapOptions && !first.isEmpty)
        // Work on the sets asks for nothing new.
        workout.completeSet()
        #expect(workout.swapQuestion == question && workout.swapOptions.map(\.id) == first)
        workout.goToNext()
        #expect(workout.swapQuestion != question && !workout.knowsSwapOptions && workout.swapOptions.isEmpty)
        await workout.findSwapOptions()
        let current = try #require(workout.current)
        #expect(!workout.swapOptions.isEmpty && workout.swapOptions.allSatisfy { $0.exercise.muscle == current.exercise.muscle })
    }

    @Test func aFailedFirstSetLowersTheWeightWithoutAsking() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        workout.completeSet()
        let middle = try #require(workout.current?.middle?.weightKg)
        workout.changeCount(up: false)
        workout.completeSet()
        #expect(!workout.asksFirstSetAnswer && workout.current?.firstSetAnswer == .zeroToOne)
        #expect(workout.currentSet?.role == .middle && workout.currentSet?.weightKg == middle - 1)
        for _ in 0..<20 { workout.changeWeight(up: false) }
        #expect(workout.currentSet?.weightKg == 0 && workout.weightNote == .noWeight)
    }

    @Test func undoingTheFirstSetTakesItsAnswerBack() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        workout.completeSet()
        let planned = try #require(workout.current).working
        let first = try #require(planned.first)
        workout.changeCount(up: false)
        workout.completeSet()
        #expect(workout.current?.firstSetAnswer == .zeroToOne && workout.current?.working.dropFirst() != planned.dropFirst())

        workout.undoSet(first.id)
        #expect(workout.current?.firstSetAnswer == nil && workout.current?.working.dropFirst() == planned.dropFirst())
        workout.changeCount(up: true)
        workout.completeSet()
        #expect(workout.asksFirstSetAnswer)
        workout.answer(.twoToThree)
        #expect(workout.current?.working.dropFirst() == planned.dropFirst())
    }

    @Test func undoingTheFirstSetKeepsWhatTheUserChanged() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        for _ in 0..<2 { workout.completeSet() }
        workout.answer(.zeroToOne)
        let middle = try #require(workout.current?.middle)
        workout.open(middle.id)
        workout.changeWeight(up: true)
        workout.changeWeight(up: true)
        let chosen = workout.current?.middle?.weightKg
        workout.undoSet(try #require(workout.current?.working.first?.id))
        #expect(workout.current?.middle?.weightKg == chosen && chosen != middle.weightKg)
    }

    /// The answer alone is no reason for more weight: the repetitions of the first set have to show that it is possible.
    @Test func aLightFirstSetKeepsThePlanUntilItShowsMore() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        workout.completeSet()
        let planned = try #require(workout.current).working, first = try #require(planned.first)
        workout.completeSet()
        workout.answer(.fourToFive)
        #expect(workout.current?.working.dropFirst() == planned.dropFirst() && workout.current?.staysAsPlanned == true)

        workout.undoSet(first.id)
        for _ in 0..<20 { workout.changeCount(up: true) }
        workout.completeSet()
        workout.answer(.fourToFive)
        let middle = try #require(workout.current?.middle), before = try #require(planned.first { $0.role == .middle })
        #expect(try #require(middle.weightKg) > #require(before.weightKg) || middle.count > before.count)
        #expect(workout.current?.staysAsPlanned == false)
    }

    @Test func theFirstWorkoutAsksAfterTheFirstWorkingSetOnly() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        workout.completeSet()
        #expect(!workout.asksFirstSetAnswer && workout.current?.doneCount == 0)
        workout.completeSet()
        #expect(workout.asksFirstSetAnswer)
        let first = workout.current?.working.first?.weightKg, middle = try #require(workout.current?.middle?.weightKg)
        workout.answer(.zeroToOne)
        #expect(!workout.asksFirstSetAnswer && workout.currentSet?.weightKg == max(middle - 1, 2))
        #expect(workout.current?.working.first?.weightKg == first)
        workout.completeSet()
        await workout.finish()
        user.store.error = nil
        user.wait(86_400)
        let again = try user.openDumbbells()
        for _ in 0..<2 { again.completeSet() }
        #expect(!again.asksFirstSetAnswer && again.current?.last != nil)
    }

    /// Every exercise of the second week was done in the first one, on another day than the workout before.
    @Test(arguments: [Experience.intermediate, .advanced])
    func theLastSetIsHeavierTheNextTimeTheExerciseIsDone(experience: Experience) async throws {
        let answered = try await TrainingScenario(
            repository: try SwiftDataTrainingRepository.inMemory(), plan: .sample(UserProfile(experience: experience, daysPerWeek: 4)))
        let silent = try await TrainingScenario(
            repository: try SwiftDataTrainingRepository.inMemory(), plan: .sample(UserProfile(experience: experience, daysPerWeek: 4)))
        for _ in 0..<4 {
            try await answered.train(spare: .two)
            try await silent.train()
        }
        func rising(_ user: TrainingScenario) throws -> [WorkoutEntry] {
            try user.open().entries.filter { entry in
                let sets = entry.working.filter { $0.role != nil }
                guard let middle = sets.first(where: { $0.role == .middle }), let last = sets.first(where: { $0.role == .last }),
                    let before = middle.weightKg, let after = last.weightKg
                else { return false }
                #expect(after == before || last.count < middle.count)
                return entry.exercise.load == .assistance ? after < before : after > before
            }
        }
        #expect(try !rising(answered).isEmpty)
        // Without an answer it takes two workouts with the exercise at the same weight.
        #expect(try rising(silent).count < rising(answered).count)
    }

    /// The middle set decides, so it is the one that is asked about.
    @Test func theQuestionAfterTheMiddleSetIsSavedWithIt() async throws {
        let user = try await TrainingScenario(
            repository: try SwiftDataTrainingRepository.inMemory(), plan: .sample(UserProfile(experience: .intermediate)))
        _ = try await user.train()
        let workout = try user.openDumbbells(1), answer = try #require(RepsInReserveAnswer.allCases.last)
        for _ in 0..<2 { workout.completeSet() }
        #expect(!workout.asksRepsInReserve)
        workout.completeSet()
        #expect(workout.asksRepsInReserve && workout.currentSet?.role == .last)
        workout.answer(answer)
        workout.completeSet()
        #expect(workout.repsInReserveAnswer == answer)
        let id = workout.current?.id
        await workout.finish()
        let sets = user.store.workouts.first?.record?.items.first { $0.exerciseID == id }?.sets
        #expect(sets?.filter { $0.repsInReserveAnswer != nil }.map(\.role) == [.middle])
    }

    /// A warm-up is neither a result nor a reason to ask before finishing.
    @Test func aWarmUpNeverCounts() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.open(), open = workout.openSetCount
        workout.completeSet()
        #expect(!workout.hasProgress && !workout.isUntouched && workout.openSetCount == open)
        workout.completeSet()
        await workout.finish()
        let log = try #require(user.store.workouts.first)
        #expect(log.exercises.map(\.sets.count) == [1] && workout.summary?.summary.setCount == 1)
        #expect(log.doneSets(of: log.exercises[0]).map(\.isWarmUp) == [true, false])
    }

    @Test func noRestAfterTheVeryLastSet() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.open()
        while workout.currentSet != nil || workout.nextIndex != nil {
            workout.completeSet()
            if workout.currentSet == nil { workout.goToNext() }
        }
        #expect(workout.openSetCount == 0 && workout.restEndsAt == nil)
    }

    @Test func anyDayCanComeFirstAndSkippedExercisesComeBack() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.open(3)
        workout.goToNext()
        while workout.currentSet != nil { workout.completeSet() }
        workout.show(workout.entries.count - 1)
        #expect(workout.nextIndex == 0)
        await workout.finish()
        #expect(user.store.workouts.first?.exercises.count == 1)
        #expect(user.store.progress.workouts(week: 1).map(\.state) == [.next, .upcoming, .done])
    }

    @Test func setsCanBeChangedAndUndone() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        for _ in 0..<2 { workout.completeSet() }
        let before = try #require(workout.current).sets.compactMap(\.weightKg)
        workout.changeWeight(up: true)
        // The finished sets stay, and the ones to come move along.
        #expect(workout.current?.sets.compactMap(\.weightKg) == [before[0], before[1], before[2] + 1, before[3] + 1])
        workout.undoSet(1)
        #expect(workout.currentSet?.id == 1 && !workout.hasProgress && workout.restEndsAt == nil)
        for _ in 0..<50 { workout.changeWeight(up: false); workout.changeCount(up: false) }
        #expect(workout.currentSet?.weightKg == 0 && workout.currentSet?.count == 1)
    }

    @Test func aMarkTakenOffByMistakeComesBack() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        for _ in 0..<2 { workout.completeSet() }
        workout.answer(.twoToThree)
        let before = workout.current?.sets, rest = workout.restEndsAt
        #expect(!workout.canBringBackMark)
        workout.toggleSet(1)
        #expect(workout.current?.sets[1].isDone == false && workout.restEndsAt == nil && workout.canBringBackMark)
        workout.bringBackMark()
        #expect(workout.current?.sets == before && workout.restEndsAt == rest && !workout.canBringBackMark)
        // Going on is an answer too.
        workout.toggleSet(1)
        workout.toggleSet(1)
        #expect(workout.current?.sets[1].isDone == true && !workout.canBringBackMark)
    }

    @Test func aDoneSetCanBeCorrectedAndStaysDone() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        for _ in 0..<2 { workout.completeSet() }
        workout.answer(.twoToThree)
        let before = try #require(workout.current).sets, next = workout.currentSet?.id
        workout.open(1)
        #expect(workout.correctsDoneSet && workout.panel == .set && workout.setToDo?.id == next)
        workout.changeWeight(up: true)
        workout.changeCount(up: true)
        let after = try #require(workout.current).sets
        #expect(after[1].isDone && after[1].count == before[1].count + 1 && after[1].weightKg != before[1].weightKg)
        #expect(Array(after[2...]) == Array(before[2...]))
        workout.completeSet()
        #expect(!workout.correctsDoneSet && workout.currentSet?.id == next && workout.current?.doneCount == 1)
    }

    /// One thing at a time: a set, a question or the way on.
    @Test func thePanelAsksForOneThing() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        // The walk has a card of its own.
        #expect(workout.walk != nil && workout.panel == .nothing)
        workout.endWalk(.skipped)
        #expect(workout.panel == .set)
        workout.completeSet()
        #expect(workout.panel == .nothing && workout.restEndsAt != nil)
        workout.endRest()
        #expect(workout.panel == .set)
        workout.completeSet()
        #expect(workout.panel == .firstSetQuestion)
        workout.answer(.twoToThree)
        #expect(workout.panel == .nothing)
        workout.completeSet()
        #expect(workout.panel == .repsInReserveQuestion)
        // Going on without an answer is fine.
        workout.endRest()
        #expect(workout.panel == .set)
        workout.completeSet()
        #expect(workout.panel == .next)
    }

    @Test func aTypedWeightMovesTheSetsToCome() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.openDumbbells()
        workout.completeSet()
        workout.enterWeight(20)
        workout.enterCount(9)
        #expect(workout.currentSet?.weightKg == 20 && workout.currentSet?.count == 9)
        #expect(workout.current?.working.dropFirst().allSatisfy { ($0.weightKg ?? 0) >= 20 } == true)
        workout.enterWeight(1_000_000)
        #expect(workout.currentSet?.weightKg == WorkoutConstants.heaviestWeightThatCanBeEnteredInKg)
    }

    @Test func aSwapForTodayLeavesThePlan() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        let workout = try user.open(), plan = user.store.plan
        await workout.findSwapOptions()
        let option = try #require(workout.swapOptions.first { !$0.needsConfirmation })
        await workout.swap(to: option, staysInPlan: false)
        #expect(workout.current?.id == option.id && user.store.plan == plan)
    }

    @Test func aFailedSaveKeepsTheWorkoutOpen() async throws {
        let user = try await TrainingScenario(repository: FakeRepository(fails: true))
        #expect(user.store.error == .unreadable)
        let workout = try user.open()
        for _ in 0..<2 { workout.completeSet() }
        await workout.finish()
        #expect(workout.summary == nil && workout.hasProgress && user.store.draft != nil)
        #expect(user.store.error == .notSaved)
    }

    @Test func discardingRemovesOnlyTheWorkoutInProgress() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        _ = try await user.train()
        let workout = try user.open()
        workout.completeSet()
        #expect(await workout.discard())
        #expect(try await repository.loadDraft() == nil)
        #expect(try await repository.workouts().count == 1)
    }

    @Test func effortIsSavedAndCanBeTakenBack() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        let summary = try #require(try await user.train().summary)
        await summary.rate(.hard)
        #expect(try await repository.workouts().first?.effort == .hard)
        await summary.rate(.hard)
        #expect(try await repository.workouts().first?.effort == nil)
    }

    @Test func deletingAWorkoutOpensItAgain() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        _ = try await user.train()
        #expect(user.store.progress.nextDay?.id == 2)
        #expect(await user.store.delete(try #require(user.store.workouts.first?.id)))
        #expect(user.store.progress.nextDay?.id == 1)
    }
}
