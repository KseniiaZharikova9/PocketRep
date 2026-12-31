import Foundation
import Testing
@testable import PocketRep

struct ModelExerciseRankingTests {
    private let rules: TrainingRules
    private let plain: TrainingPlanEditor
    private let ranked: TrainingPlanEditor

    init() async throws {
        rules = try .test()
        plain = TrainingPlanEditor(rules: rules)
        ranked = TrainingPlanEditor(rules: rules, ranking: try await ModelExerciseRanking.loaded())
    }

    private static let areas: [Set<Limitation>] = [
        [], [.knee], [.lowerBack], [.shoulder], [.knee, .lowerBack], [.knee, .shoulder], [.lowerBack, .shoulder], Set(Limitation.allCases),
    ]

    /// Every answer of the onboarding that decides what is allowed. Only the order may differ.
    @Test(arguments: areas, Experience.allCases)
    func theChoicesAreTheSame(areas: Set<Limitation>, level: Experience) throws {
        let validator = PlanValidator(rules: rules)
        var checked = 0, changed = 0
        for sex in Sex.allCases {
            for days in UserProfile.daysChoices {
                for split in TrainingSplit.choices(daysPerWeek: days) {
                    let age = [20, 45, 72][checked % 3]
                    let profile = UserProfile(
                        age: age, sex: sex, experience: level, daysPerWeek: days, limitations: areas, preferredSplit: split)
                    let plan = TrainingPlan(profile: profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
                    let day = plan.schedule.days[checked % plan.schedule.days.count]
                    for item in day.exercises {
                        let old = plain.alternatives(to: item.exerciseID, onDay: day.id, in: plan, history: [], hurts: false)
                        let new = ranked.alternatives(to: item.exerciseID, onDay: day.id, in: plan, history: [], hurts: false)
                        #expect(new.map(\.id).sorted() == old.map(\.id).sorted())
                        if new.map(\.id) != old.map(\.id) { changed += 1 }
                        let hurting = ranked.alternatives(to: item.exerciseID, onDay: day.id, in: plan, history: [], hurts: true)
                        let pattern = rules.catalog[item.exerciseID]?.pattern
                        #expect(hurting.allSatisfy { $0.exercise.pattern != pattern })
                        #expect(hurting.isEmpty == old.allSatisfy { $0.exercise.isChoice(for: areas) || $0.exercise.pattern == pattern })
                        // First what fills no gap, and there the same movement first.
                        let places = new.map { ($0.exercise.role == .secondary ? 2 : 0) + ($0.exercise.pattern == pattern ? 0 : 1) }
                        #expect(places == places.sorted())
                        #expect(Set(hurting.map(\.id)).isSubset(of: old.map(\.id)) && Set(hurting.map(\.id)).count == hurting.count)
                        for option in new where !option.needsConfirmation {
                            #expect(
                                rules.selector.isAllowed(option.exercise, for: profile)
                                    && option.exercise.mainMuscle == rules.catalog[item.exerciseID]?.mainMuscle)
                        }
                        // The first choice goes through the same checks as any plan.
                        if let first = new.first(where: { !$0.needsConfirmation }) {
                            let next = ranked.replacing(item.exerciseID, with: first.id, onDay: day.id, in: plan)
                            #expect(validator.issues(in: next.schedule, for: profile).isEmpty)
                            for language in AppLanguage.allCases { #expect(try !CatalogText.app(language)(first.exercise.name).isEmpty) }
                        }
                    }
                    checked += 1
                }
            }
        }
        // With everything protected there is hardly a choice left to put in order.
        #expect(checked > 0 && (changed > 0 || areas.count == Limitation.allCases.count))
    }

    @Test func aMovementThatHurtsIsNotOfferedAgain() throws {
        let profile = UserProfile(experience: .intermediate)
        let plan = TrainingPlan(profile: profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
        let day = try #require(plan.schedule.days.first { $0.exercises.contains { $0.exerciseID == "dumbbell-bench-press" } })
        let options = ranked.alternatives(to: "dumbbell-bench-press", onDay: day.id, in: plan, history: [], hurts: true).map(\.id)
        #expect(!options.isEmpty && !options.contains("machine-chest-press") && !options.contains("bench-press"))
    }

    /// Both triceps exercises are the same movement, so there is nothing to offer in Adjust.
    @Test func withoutAnotherMovementNothingIsOffered() throws {
        let profile = UserProfile(experience: .intermediate)
        var plan = TrainingPlan(profile: profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
        let day = plan.schedule.days[0]
        plan.schedule = WeekSchedule(days: [
            day.with([PlannedExercise(exerciseID: "triceps-pushdown", sets: 3, target: 8...12, restSeconds: 90, repsInReserve: 2)])
        ])
        let advisor = AdjustmentBuilder(editor: ranked, workoutBuilder: try .test())
        #expect(advisor.alternatives(to: "triceps-pushdown", hurts: true, plan: plan, history: []).isEmpty)
        #expect(
            advisor.alternatives(to: "triceps-pushdown", hurts: false, plan: plan, history: []).map(\.id).contains(
                "triceps-extension-machine"))
    }

    @Test func theSameMovementComesFirst() throws {
        let profile = UserProfile(experience: .intermediate, daysPerWeek: 4)
        let plan = TrainingPlan(profile: profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
        func options(_ id: Exercise.ID, hurts: Bool = false) throws -> [Exercise] {
            let day = try #require(plan.schedule.days.first)
            var week = plan
            week.schedule = WeekSchedule(days: [
                day.with([PlannedExercise(exerciseID: id, sets: 3, target: 8...12, restSeconds: 90, repsInReserve: 2)])
            ])
            return ranked.alternatives(to: id, onDay: day.id, in: week, history: [], hurts: hurts).map(\.exercise)
        }
        let pulls = try options("lat-pulldown").map(\.id)
        let assisted = try #require(pulls.firstIndex(of: "assisted-pull-up")),
            row = try #require(try options("lat-pulldown").firstIndex { $0.pattern == .horizontalPull })
        #expect(assisted < row)
        // The leg press hurts: no other squat, but something for the same muscle.
        let legs = try options("leg-press", hurts: true)
        #expect(!legs.isEmpty && legs.allSatisfy { $0.pattern != .squat && $0.mainMuscle == .quads })
        #expect(try options("back-squat", hurts: true).allSatisfy { $0.pattern != .squat })
    }

    /// Changes to a plan stay with the fixed rotation.
    @Test func changesDoNotUseTheModel() throws {
        for level in Experience.allCases {
            let profile = UserProfile(experience: level)
            let plan = TrainingPlan(profile: profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
            for change in [PlanChange.days(4), .emphasize(.back), .newPlan] {
                let one = plain.changing([change], in: plan, history: [], on: .now),
                    two = ranked.changing([change], in: plan, history: [], on: .now)
                #expect(one?.schedule == two?.schedule)
            }
        }
    }

    @Test func beforeTheFileIsReadThePresentOrderStays() async throws {
        let loading = MovementModelAdapter(logger: .test)
        let profile = UserProfile(),
            editor = TrainingPlanEditor(rules: rules, ranking: ModelExerciseRanking(catalog: rules.catalog, scoring: loading))
        let plan = TrainingPlan(profile: profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
        let day = plan.schedule.days[0], id = day.exercises[0].exerciseID
        func ids(_ editor: TrainingPlanEditor) -> [String] {
            editor.alternatives(to: id, onDay: day.id, in: plan, history: [], hurts: false).map(\.id)
        }
        #expect(ids(editor) == ids(plain))
        await loading.load()
        #expect(ids(editor) == ids(ranked))
    }
}
