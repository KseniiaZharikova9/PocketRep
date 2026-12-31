import Foundation
import Testing
@testable import PocketRep

/// The order of a workout, for every combination of answers.
struct ExerciseOrderTests {
    @Test func everyPlanFollowsTheOrderRules() throws {
        let rules = try TrainingRules.test()
        var neighbours = 0
        for profile in TrainingPlanBuilderTests.profiles {
            for day in try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile).days {
                let exercises = day.exercises.compactMap { rules.catalog[$0.exerciseID] }
                let compound = exercises.filter { $0.pattern.movement == .compound }
                let heavy = compound.map { rules.numbers.heavyFirst.contains($0.id) }
                #expect(heavy == heavy.sorted { $0 && !$1 })
                #expect(exercises.last?.pattern.movement == .core || !exercises.contains { $0.pattern.movement == .core })
                if let bridge = exercises.firstIndex(where: { $0.pattern == .hipThrust }),
                    let opener = exercises.firstIndex(where: { $0.pattern == .hipAbduction })
                {
                    #expect(opener < bridge && day.exercises[opener].repsInReserve >= 4)
                }
                let pairs = zip(compound, compound.dropFirst()).count { $0.muscle == $1.muscle }
                // Only when heavy lifts come first or one muscle has most of the exercises.
                let most = Dictionary(grouping: compound, by: \.muscle).values.map(\.count).max() ?? 0
                if pairs > 0, !heavy.contains(true), most <= (compound.count + 1) / 2 {
                    neighbours += pairs; print("ORDER", exercises.map(\.id))
                }
            }
        }
        #expect(neighbours == 0)
    }

    @Test func beginnersKeepThreeSetsAndShortWorkouts() throws {
        let editor = TrainingPlanEditor(rules: try .test()), workoutBuilder = try NextWorkoutBuilder.test()
        var plan = try TrainingPlan.sample(UserProfile(goal: .muscle))
        let ids = Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID))
        for block in 1...3 {
            let sets = plan.schedule.days.flatMap(\.exercises).map(\.sets)
            #expect(
                plan.block == block
                    && (sets.allSatisfy { $0 == workoutBuilder.scheme.workingSets }
                        && plan.schedule.days.allSatisfy { $0.exercises.count <= 5 })
            )
            #expect(PlanValidator(rules: try .test()).issues(in: plan.schedule, for: plan.profile).isEmpty)
            plan = editor.startingNextBlock(plan)
        }
        #expect(Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID)) == ids)
    }

    @Test func theRuleFileIsCompleteAndEveryReasonHasText() throws {
        let book = try JSONFileLoader<TrainingRuleBook>(name: ResourceNames.trainingRules).load()
        for id in RuleID.allCases {
            #expect(book[id]?.sources.isEmpty == false || book[id]?.evidence == .preference, "\(id)")
            for language in AppLanguage.allCases {
                let text = try CatalogText.app(language)(id.reason)
                #expect(text.contains(" ") && !text.contains(id.rawValue), "\(id) \(language)")
            }
        }
    }
}
