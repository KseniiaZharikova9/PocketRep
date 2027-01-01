import Foundation
import Testing
@testable import PocketRep

@MainActor
struct AdjustViewModelTests {
    private let workoutBuilder: NextWorkoutBuilder
    private let editor: TrainingPlanEditor

    init() throws {
        workoutBuilder = try .test()
        editor = TrainingPlanEditor(rules: try .test())
    }

    private func user(workouts: Int = 4, _ profile: UserProfile = UserProfile(experience: .intermediate)) async throws -> TrainingScenario {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory(), plan: try .sample(profile))
        for _ in 0..<workouts { _ = try await user.train() }
        return user
    }

    private func model(_ user: TrainingScenario) -> AdjustViewModel {
        AdjustViewModel(store: user.store, workoutBuilder: workoutBuilder, editor: editor, now: { user.date })
    }

    private func proposal(_ option: AdjustOption, _ model: AdjustViewModel) throws -> PlanProposal {
        guard case .propose(let proposal) = model.result(for: option) else { throw FakeError() }
        return proposal
    }

    private func rate(_ effort: Effort, _ user: TrainingScenario) async throws {
        var last = try #require(user.store.workouts.first)
        last.effort = effort
        #expect(await user.store.update(last))
    }

    private nonisolated static let changing: [AdjustOption] = [
        .shorter(minutes: 20), .sore(.legs), .sore(.upperBody), .tired, .recovered, .tooEasy, .tooHard,
        .hurts(.knee), .hurts(.shoulder), .hurts(.lowerBack), .focus(.back), .focus(.quads),
    ]

    /// Looking changes nothing. What is shown is what is saved. Undo brings everything back, and a second tap adds nothing.
    @Test(arguments: changing)
    func everyOptionIsShownAppliedOnceAndUndone(option: AdjustOption) async throws {
        let user = try await user(), model = model(user)
        let before = user.store.plan
        let proposal = try proposal(option, model)
        #expect(user.store.plan == before)
        #expect(await model.apply(option, proposal))
        #expect(user.store.plan == proposal.after)
        #expect(PlanValidator(rules: try .test()).issues(in: proposal.after.schedule, for: proposal.after.profile).isEmpty)
        if let next = proposal.next {
            let day = try #require(user.store.progress.nextDay)
            let draft = workoutBuilder.draft(
                for: day, position: WorkoutPosition(block: 1, week: 1, day: day.id), plan: user.store.plan, history: user.store.workouts,
                personal: .none, now: user.date)
            #expect(draft.entries.map(\.exerciseID) == next.after.exercises && draft.allSets.count == next.after.sets)
            for entry in draft.entries {
                #expect(
                    (entry.sets.first { $0.role == .middle } ?? entry.working.first)?.weightKg
                        == next.after.targets[entry.exerciseID]?.weightKg)
            }
        }
        if case .propose = model.result(for: option) { Issue.record("\(option) can be added twice") }
        #expect(await !model.apply(option, proposal))
        #expect(await user.store.undoChange())
        #expect(user.store.plan.state == before.state)
    }

    @Test func aSwapReplacesOneExerciseEverywhere() async throws {
        let user = try await user(), model = model(user)
        #expect(!model.planned.isEmpty)
        for old in model.planned {
            guard let new = model.alternatives(to: old.id, hurts: false).first else { continue }
            let after = try proposal(.swap(old.id, with: new.id), model).after
            #expect(new.mainMuscle == old.mainMuscle && !after.schedule.days.flatMap(\.exercises).contains { $0.exerciseID == old.id })
            for day in after.schedule.days { #expect(Set(day.exercises.map(\.exerciseID)).count == day.exercises.count) }
        }
    }

    @Test func weightMovesByOneSmallStep() async throws {
        let user = try await user(), model = model(user), catalog = workoutBuilder.catalog
        try await rate(.right, user)
        for option in [AdjustOption.tooEasy, .tooHard] {
            let next = try #require(try proposal(option, model).next)
            for (id, new) in next.after.targets {
                guard let exercise = catalog[id], exercise.load != .assistance,
                    let last = workoutBuilder.lastWeight(of: id, machine: 1, in: user.store.workouts),
                    let weight = new.weightKg
                else { continue }
                #expect(
                    option == .tooEasy
                        ? weight >= last && weight <= last * (1 + workoutBuilder.scheme.steps.largestUp) + 0.01
                        : weight <= last && weight > 0 && weight >= last * (1 - workoutBuilder.scheme.steps.largestDown) - 0.01,
                    "\(id) \(last) \(weight)")
            }
        }
        try await rate(.hard, user)
        #expect(model.result(for: .tooEasy) == .say(.noHeavier))
        #expect(await model.apply(.tooHard, try proposal(.tooHard, model)))
    }

    /// Light and heavy, or 20 and 45 minutes, cannot both count.
    @Test func theNewerOfTwoOppositesCounts() async throws {
        let user = try await user(), model = model(user)
        for option in [AdjustOption.tooEasy, .tooHard, .shorter(minutes: 45), .shorter(minutes: 20)] {
            guard case .propose(let proposal) = model.result(for: option) else { continue }
            #expect(await model.apply(option, proposal))
        }
        #expect(user.store.plan.adjustments.map(\.kind) == [.lighter, .shorter(minutes: 20)])
    }

    /// The user is told before the change is applied, and only when no second exercise fits.
    @Test func aTimeLimitThatLeavesOneExerciseSaysSo() async throws {
        var counts: Set<Int> = []
        for goal in Goal.allCases {
            for experience in Experience.allCases {
                let model = model(try await user(workouts: 1, UserProfile(goal: goal, experience: experience)))
                for minutes in PlanConstants.timeLimitChoicesInMinutes {
                    guard case .propose(let proposal) = model.result(for: .shorter(minutes: minutes)), let next = proposal.next else {
                        continue
                    }
                    counts.insert(next.after.exercises.count)
                    #expect(proposal.notes.contains(.oneExerciseLeft) == (next.after.exercises.count == 1))
                }
            }
        }
        #expect(counts.contains(1) && counts.contains { $0 > 1 })
    }

    @Test func nothingIsADeadEndWithoutAnyHistory() async throws {
        let user = try await user(workouts: 0), model = model(user)
        #expect(model.result(for: .stillIll) == .say(.restNow))
        #expect(model.result(for: .tooEasy) == .say(.firstSetTells))
        let easier = try #require(try proposal(.tooHard, model).next)
        #expect(easier.after.sets < easier.before.sets || easier.after.targets != easier.before.targets)
        #expect(user.store.plan.changes.isEmpty)
    }

    @Test func aProtectedAreaKeepsTheOthers() async throws {
        let user = try await user(workouts: 1, UserProfile(limitations: [.shoulder])), model = model(user)
        #expect(model.result(for: .hurts(.shoulder)) == .say(.alreadyProtected))
        let proposal = try proposal(.hurts(.knee), model)
        #expect(
            proposal.after.profile.limitations == [.shoulder, .knee] && proposal.after.block == proposal.before.block
                && proposal.notes.contains(.pain))
    }

    @Test func anOpenWorkoutIsNotChanged() async throws {
        let user = try await user(), model = model(user)
        let proposal = try proposal(.tired, model)
        _ = try user.open()
        #expect(await !model.apply(.tired, proposal))
    }
}
