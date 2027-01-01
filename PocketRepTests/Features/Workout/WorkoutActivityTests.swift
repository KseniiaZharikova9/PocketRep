import Foundation
import Testing
@testable import PocketRep

/// The workout as it is led from the Lock Screen only.
@MainActor
struct WorkoutActivityTests {
    /// The most ActivityKit accepts.
    private static let largestStateInBytes = 4096

    private let activity = FakeWorkoutActivity()

    private func user(_ repository: any TrainingRepository) async throws -> TrainingScenario {
        try await TrainingScenario(repository: repository, activity: activity)
    }

    private func user() async throws -> TrainingScenario { try await user(try SwiftDataTrainingRepository.inMemory()) }

    /// Presses a button that is on the screen now.
    private func press(_ command: WorkoutCommand, _ user: TrainingScenario, isTimeUp: Bool = false) async throws {
        let shown = try #require(activity.shown), step = shown.visibleStep(isTimeUp: isTimeUp)
        let buttons = step.answers + [step.mainButton, shown.pauseButton].compactMap { $0 } + step.otherButtons
        #expect(buttons.contains { $0.command == command }, "\(command) is not in \(buttons.map(\.command))")
        await user.workoutCoordinator.perform(command, stepID: step.id)
    }

    @Test(arguments: AppLanguage.allCases)
    func aWholeWorkoutNeedsOnlyTheLockScreen(language: AppLanguage) async throws {
        activity.locale = language.locale
        let user = try await user(), workout = try user.open()
        var presses = 0
        while workout.summary == nil, presses < 500 {
            presses += 1
            let shown = try #require(activity.shown), step = shown.step
            #expect(!step.title.isEmpty && !step.caption.isEmpty)
            #expect(try JSONEncoder().encode(shown).count < Self.largestStateInBytes)
            let next = try #require(step.answers.first ?? step.mainButton)
            user.wait(5)
            try await press(next.command, user)
        }
        let log = try #require(user.store.workouts.first)
        #expect(log.exercises.count == workout.entries.count && activity.isFinished)
        #expect(log.exercises.flatMap(\.sets).count == workout.entries.flatMap(\.working).count)
        #expect(log.record?.walks?.allSatisfy { $0.outcome == .done } == true)
    }

    /// As in the app: the first working set is 1, and the warm-up has no number.
    @Test func theIslandNamesTheSetToDoNow() async throws {
        let user = try await user(), workout = try user.open()
        var presses = 0
        while workout.summary == nil, presses < 500 {
            presses += 1
            let step = try #require(activity.shown).step
            if case .completeSet = step.mainButton?.command, let set = workout.currentSet {
                let total = try #require(workout.current).working.count
                #expect(step.short == (set.isWarmUp ? "W" : "\(set.id)/\(total)"))
                #expect(set.isWarmUp || (1...total).contains(set.id))
            }
            user.wait(5)
            try await press(try #require(step.answers.first ?? step.mainButton).command, user)
        }
        #expect(workout.summary != nil)
    }

    @Test func aSecondTapDoesNotMarkTheNextSet() async throws {
        let user = try await user(), workout = try user.open()
        for place in [workout.walk?.place].compactMap({ $0 }) where place == .before { workout.endWalk(.skipped) }
        let step = try #require(activity.shown?.step)
        await user.workoutCoordinator.perform(.completeSet, stepID: step.id)
        await user.workoutCoordinator.perform(.completeSet, stepID: step.id)
        #expect(workout.entries.flatMap(\.sets).count(where: \.isDone) == 1)
    }

    @Test func theNextSetIsReadyWhenTheRestIsOverWhileTheAppSleeps() async throws {
        let user = try await user(), workout = try user.open()
        workout.endWalk(.skipped)
        workout.completeSet()
        let shown = try #require(activity.shown), rest = try #require(shown.timer)
        #expect(rest.end == workout.restEndsAt && shown.stepAfterTimer?.mainButton?.command == .completeSet)
        user.wait(TimeInterval(WorkoutConstants.restAfterWarmUpInSeconds + 1))
        try await press(.completeSet, user, isTimeUp: true)
        #expect(workout.entries[0].sets.count(where: \.isDone) == 2)
    }

    @Test func aPauseStopsEveryClock() async throws {
        let user = try await user(), workout = try user.open()
        workout.endWalk(.skipped)
        workout.completeSet()
        let end = try #require(workout.restEndsAt), start = workout.clockStart
        user.wait(10)
        try await press(.pause, user)
        #expect(user.alerts.scheduled == nil && activity.shown?.pausedAt == user.date)
        user.wait(600)
        #expect(workout.restEndsAt == end)
        try await press(.resume, user)
        #expect(workout.restEndsAt == end.addingTimeInterval(600) && workout.clockStart == start.addingTimeInterval(600))
        #expect(user.alerts.scheduled == workout.restEndsAt)
        user.wait(50)
        await workout.finish()
        #expect(workout.summary == nil)
        workout.completeSet()
        user.wait(60)
        await workout.finish()
        let log = try #require(user.store.workouts.first)
        #expect(log.record?.pausedSeconds == 600)
        #expect(WorkoutSummary(workout: log, earlierWorkouts: [], catalog: try .test()).minutes == 2)
    }

    @Test func aPausedWalkGoesOnWhereItStopped() async throws {
        let user = try await user(), workout = try user.open()
        try #require(workout.walk?.place == .before)
        try await press(.startWalk, user)
        let end = try #require(workout.walk?.endsAt)
        user.wait(30)
        workout.pause()
        user.wait(120)
        workout.resume()
        #expect(workout.walk?.endsAt == end.addingTimeInterval(120))
        #expect(activity.shown?.timer?.end == end.addingTimeInterval(120))
    }

    @Test func doingASetEndsThePause() async throws {
        let user = try await user(), workout = try user.open()
        workout.endWalk(.skipped)
        workout.pause()
        user.wait(100)
        workout.completeSet()
        #expect(
            workout.pausedAt == nil
                && workout.restEndsAt == user.date.addingTimeInterval(TimeInterval(WorkoutConstants.restAfterWarmUpInSeconds)))
    }

    /// The system starts the app for a button when it was closed.
    @Test func aButtonWorksAfterTheAppWasClosed() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let plan = try TrainingPlan.sample()
        try await repository.save(plan)
        let first = try await user(repository), workout = try first.open()
        workout.endWalk(.skipped)
        await first.store.finishSaving()
        let step = try #require(activity.shown?.step)

        let coordinator = AppCoordinator(openStore: { repository }, canRun: { _, _ in true }, logger: .test)
        let workoutBuilder = try NextWorkoutBuilder.test(), editor = TrainingPlanEditor(rules: try .test())
        let sessions = TrainingSessionKeeper { [activity] plan, repository in
            let store = TrainingStore(plan: plan, repository: repository, editor: editor, logger: .test)
            return TrainingSession(
                store: store,
                workoutCoordinator: WorkoutCoordinator(
                    store: store, workoutBuilder: workoutBuilder, alerts: FakeRestAlerts(), activity: activity))
        }
        let remote = WorkoutRemote(coordinator: coordinator, sessions: sessions)
        // Both at once, like a screen that opens while the button works.
        async let start: Void = coordinator.start()
        await remote.perform(.completeSet, stepID: step.id)
        await start
        #expect(try await repository.loadDraft()?.entries.first?.sets.first?.isDone == true)
        guard case .ready(let opened) = coordinator.phase else { return #expect(Bool(false), "The plan is not open") }
        #expect(sessions.session(for: opened, repository: repository).store.draft?.entries.first?.sets.first?.isDone == true)
    }

    @Test func discardingTakesTheWorkoutOffTheLockScreen() async throws {
        let user = try await user(), workout = try user.open()
        #expect(await workout.discard())
        #expect(activity.shown == nil && activity.endCount == 1)
    }
}
