import Foundation
import Testing
@testable import PocketRep

struct TrainingPlanEditorTests {
    private let rules: TrainingRules
    private let editor: TrainingPlanEditor

    init() throws {
        rules = try .test()
        editor = TrainingPlanEditor(rules: rules)
    }

    private func plan(_ experience: Experience = .intermediate, limits: Set<Limitation> = [], days: Int = 3) throws -> TrainingPlan {
        try .sample(UserProfile(goal: .strength, experience: experience, daysPerWeek: days, limitations: limits))
    }

    private func expectSafe(_ plan: TrainingPlan) {
        let issues = PlanValidator(rules: rules).issues(in: plan.schedule, for: plan.profile, confirmed: plan.confirmedBars)
        #expect(issues.isEmpty, "\(issues)")
    }

    private func bars(in plan: TrainingPlan) -> Set<Exercise.ID> {
        Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID).filter { rules.catalog[$0]?.load == .barbell })
    }

    private func log(_ id: Exercise.ID, _ sets: [SetLog], effort: Effort? = nil) -> WorkoutLog {
        let date = Date(timeIntervalSinceReferenceDate: 0)
        return WorkoutLog(
            position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: date, finishedAt: date,
            exercises: [ExerciseLog(exerciseID: id, sets: sets)], effort: effort)
    }

    @Test func onlyExperiencedUsersAreAskedAndOnlyOnce() throws {
        #expect(editor.emptyBarQuestions(for: try plan(.beginner), history: []).isEmpty)
        let asked = try plan()
        let checks = editor.emptyBarQuestions(for: asked, history: [])
        #expect(
            Set(checks.map(\.id)) == [
                "back-squat", "barbell-rdl", "bench-press", "barbell-row", "overhead-press", "hip-thrust", "deadlift", "barbell-curl",
            ])
        #expect(checks.allSatisfy { !$0.isEarned })
        let answered = editor.answering(Dictionary(uniqueKeysWithValues: checks.map { ($0.id, false) }), in: asked, history: [])
        #expect(editor.emptyBarQuestions(for: answered, history: []).isEmpty)
        #expect(answered.schedule == asked.schedule && bars(in: answered).isEmpty)
        expectSafe(answered)
    }

    @Test(arguments: [2, 3, 4, 5])
    func aYesPutsTheEmptyBarIntoThePlan(days: Int) throws {
        let before = try plan(days: days)
        let all = Dictionary(uniqueKeysWithValues: editor.emptyBarQuestions(for: before, history: []).map { ($0.id, true) })
        let after = editor.answering(all, in: before, history: [])
        expectSafe(after)
        #expect(bars(in: after).isSubset(of: Set(all.keys)) && bars(in: after).count >= 4)
        for item in after.schedule.days.flatMap(\.exercises) where rules.catalog[item.exerciseID]?.load == .barbell {
            let first = try NextWorkoutBuilder.test().progression
                .weightSuggestion(
                    for: .init(item: item, exercise: try #require(rules.catalog[item.exerciseID]), profile: after.profile, history: []))
            #expect(first.weightKg == 20 && first.reason == .emptyBar)
        }
        // Opening the app again does not take the bar away.
        #expect(editor.updated(after, keeping: []) == after)
    }

    @Test(arguments: Limitation.allCases)
    func protectedAreasWinOverAYes(limit: Limitation) throws {
        let before = try plan(limits: [limit])
        let everything = Dictionary(uniqueKeysWithValues: rules.catalog.exercises.map { ($0.id, true) })
        let after = editor.answering(everything, in: before, history: [])
        expectSafe(after)
        for item in after.schedule.days.flatMap(\.exercises) {
            #expect(rules.catalog[item.exerciseID]?.avoidFor.contains(limit) == false)
        }
        for day in after.schedule.days {
            for item in day.exercises {
                for option in editor.alternatives(to: item.exerciseID, onDay: day.id, in: after, history: [], hurts: false) {
                    // The one exception is asked about first and is done light and shallow.
                    #expect(
                        !option.exercise.avoidFor.contains(limit) || (option.needsConfirmation && option.exercise.isChoice(for: [limit])))
                }
            }
        }
    }

    @Test func goodDumbbellResultsAreAnOfferNotASwitch() throws {
        let beginner = try plan(.beginner)
        let strong = log("dumbbell-bench-press", [SetLog(count: 8, weightKg: 12.5), SetLog(count: 8, weightKg: 13)])
        #expect(editor.emptyBarQuestions(for: beginner, history: [strong]).isEmpty)
        #expect(
            editor.emptyBarQuestions(for: beginner, history: [strong, log("dumbbell-bench-press", [SetLog(count: 8, weightKg: 10)])])
                .isEmpty)
        #expect(
            editor.emptyBarQuestions(
                for: beginner, history: [strong, log("dumbbell-bench-press", strong.exercises[0].sets, effort: .hard)]
            ).isEmpty)
        let history = [strong, strong]
        let offer = editor.emptyBarQuestions(for: beginner, history: history)
        #expect(offer.map(\.id) == ["bench-press"] && offer[0].isEarned)
        #expect(editor.updated(beginner, keeping: []).schedule == beginner.schedule)

        let declined = editor.answering(["bench-press": false], in: beginner, history: history)
        #expect(declined.schedule == beginner.schedule && editor.emptyBarQuestions(for: declined, history: history).isEmpty)
        let accepted = editor.answering(["bench-press": true], in: beginner, history: history)
        #expect(bars(in: accepted) == ["bench-press"])
        expectSafe(accepted)
    }

    @Test func everySwapGivesAValidPlan() throws {
        for experience in Experience.allCases {
            let plan = try plan(experience)
            for day in plan.schedule.days {
                for item in day.exercises {
                    let muscle = rules.catalog[item.exerciseID]?.muscle
                    for option in editor.alternatives(to: item.exerciseID, onDay: day.id, in: plan, history: [], hurts: false) {
                        #expect(option.exercise.muscle == muscle)
                        var next = plan
                        if option.needsConfirmation {
                            #expect(editor.replacing(item.exerciseID, with: option.id, onDay: day.id, in: next) == next)
                            next.emptyBarAnswers[option.id] = .yes
                        }
                        next = editor.replacing(item.exerciseID, with: option.id, onDay: day.id, in: next)
                        #expect(next.schedule != plan.schedule)
                        expectSafe(next)
                    }
                }
            }
        }
    }

    @Test func answersAreSavedAndOldProgramsStillOpen() throws {
        var plan = try plan()
        plan.emptyBarAnswers = ["back-squat": .yes]
        let data = try JSONEncoder().encode(plan)
        #expect(try JSONDecoder().decode(TrainingPlan.self, from: data) == plan)
        var old = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        old["barAnswers"] = nil
        #expect(try JSONDecoder().decode(TrainingPlan.self, from: JSONSerialization.data(withJSONObject: old)).emptyBarAnswers.isEmpty)
    }
}
