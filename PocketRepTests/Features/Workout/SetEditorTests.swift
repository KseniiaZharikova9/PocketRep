import Foundation
import Testing
@testable import PocketRep

/// The sets after a tap, without a workout on the screen.
@MainActor
struct SetEditorTests {
    private let editor: SetEditor

    init() async throws {
        let user = try await TrainingScenario(repository: FakeRepository())
        editor = SetEditor(
            entry: try #require(user.openDumbbells().current), workoutBuilder: try .test(), profile: user.store.plan.profile)
    }

    private func after(_ sets: [WorkoutDraft.Row]) -> SetEditor {
        let old = editor.entry
        let entry = WorkoutEntry(
            planned: old.planned, exercise: old.exercise, sets: sets, last: old.last, weightSuggestion: old.weightSuggestion,
            firstSetAnswer: old.firstSetAnswer, machine: old.machine, steps: old.steps)
        return SetEditor(entry: entry, workoutBuilder: editor.workoutBuilder, profile: editor.profile)
    }

    @Test func aNewWeightMovesOnlyTheSetsToCome() throws {
        let working = editor.entry.working
        let first = try #require(working.first), second = try #require(working.dropFirst().first), last = try #require(working.last)
        let editor = after(editor.marking(first, doneAt: .now))
        let sets = try #require(editor.changingWeight(of: second, up: true))
        for (old, new) in zip(editor.entry.sets, sets) {
            let moves = old.id >= second.id
            #expect(moves ? (new.weightKg ?? 0) > (old.weightKg ?? 0) : new == old)
        }
        let lastOnly = try #require(editor.changingWeight(of: last, up: true))
        #expect(lastOnly.dropLast() == editor.entry.sets.dropLast() && lastOnly.last != editor.entry.sets.last)
    }

    @Test func aDoneSetIsCorrectedAlone() throws {
        let first = try #require(editor.entry.working.first)
        let editor = after(editor.marking(first, doneAt: .now)), done = try #require(editor.entry.working.first)
        let heavier = try #require(editor.enteringWeight((done.weightKg ?? 0) + 10, for: done))
        #expect(zip(editor.entry.sets, heavier).allSatisfy { $0.id == done.id ? $0 != $1 && $1.isDone : $0 == $1 })
    }

    @Test func aMarkComesOffWithoutATrace() throws {
        let first = try #require(editor.entry.working.first)
        #expect(after(editor.marking(first, doneAt: .now)).unmarking(first.id) == editor.entry.sets)
    }

    @Test func noSetToComeIsHeavierThanTheLastPlate() throws {
        let first = try #require(editor.entry.working.first), editor = after(editor.marking(first, doneAt: .now))
        let sets = editor.limitingWeight(to: 1)
        #expect(sets.filter { !$0.isDone }.allSatisfy { ($0.weightKg ?? 0) <= 1 })
        #expect(sets.first { $0.id == first.id }?.weightKg == first.weightKg)
    }

    @Test func anAnswerChangesOnlyTheSetsToComeAndCanBeTakenBack() throws {
        let first = try #require(editor.entry.working.first), editor = after(editor.marking(first, doneAt: .now))
        let lighter = editor.answering(.zeroToOne, after: first)
        #expect(lighter != editor.entry.sets && lighter.filter(\.isDone) == editor.entry.sets.filter(\.isDone))
        #expect(after(lighter).takingBackFirstSetAnswer() == editor.entry.sets)
    }
}
