import Foundation
import Testing
@testable import PocketRep

struct ModelExerciseChooserTests {
    private let rules: TrainingRules
    private let model: MovementModelAdapter
    private let chooser: ModelExerciseChooser
    private let rotation: RotationExerciseChooser

    init() async throws {
        rules = try .test()
        model = await .loaded()
        chooser = ModelExerciseChooser(selector: rules.selector, scoring: model)
        rotation = RotationExerciseChooser(selector: rules.selector)
    }

    private func week(for profile: UserProfile) -> [[MuscleGroup]] {
        WeekTemplate(for: profile, mostExercisesOfBeginners: rules.scheme.mostExercisesOfBeginners).days.map(\.muscles)
    }

    private func mostRepeats(_ week: [[Exercise.ID]]) -> Int { Dictionary(grouping: week.joined()) { $0 }.values.map(\.count).max() ?? 0 }

    // MARK: The reference

    /// The reference repeats an exercise more than twice where a protected area leaves few. There, and only there, the app differs.
    @Test func theWeeksMatchTheReference() throws {
        let cases = try PlanCase.all()
        var different = 0
        for item in cases {
            let rules = try item.rules()
            // The app has no five days of full body. Such a case still checks the choice itself.
            #expect(week(for: item.profile) == item.slots || "\(item.profile.split)" != item.split)
            let own = try ModelExerciseChooser(selector: rules.selector, scoring: model)
                .exercises(for: item.slots, request: ExerciseRequest(profile: item.profile)).map { $0.map(\.id) }
            guard own != item.week else { continue }
            different += 1
            #expect(!item.limitations.isEmpty && mostRepeats(item.week) > PlanConstants.workoutsPerWeekWithSameExercise)
            #expect(mostRepeats(own) <= mostRepeats(item.week))
        }
        #expect(cases.count == 80 && different == 18)
    }

    // MARK: The rules stay in charge

    /// Every answer of the onboarding that decides what is allowed, with the check every plan goes through.
    @Test func everyProfileGetsAValidPlan() throws {
        let builder = TrainingPlanBuilder(rules: rules, chooser: chooser), validator = PlanValidator(rules: rules)
        for profile in TrainingPlanBuilderTests.profiles where profile.goal == .muscle {
            let issues = validator.issues(in: try builder.makeSchedule(for: profile), for: profile)
            #expect(issues.isEmpty, "\(profile): \(issues)")
        }
    }

    /// With a protected area one exercise is not in the week more often than the rotation has it.
    @Test func protectedAreasRepeatNothingMoreOften() throws {
        for profile in TrainingPlanBuilderTests.profiles where profile.goal == .muscle && !profile.limitations.isEmpty {
            let days = week(for: profile), request = ExerciseRequest(profile: profile)
            let own = try chooser.exercises(for: days, request: request).map { $0.map(\.id) }
            let usual = rotation.exercises(for: days, request: request).map { $0.map(\.id) }
            #expect(
                mostRepeats(own) <= max(mostRepeats(usual), PlanConstants.workoutsPerWeekWithSameExercise), "\(profile): \(own) \(usual)")
            #expect(own.map(\.count) == usual.map(\.count))
        }
    }

    @Test func legsAndChestBeginWithSeveralJoints() throws {
        for level in Experience.allCases {
            for days in UserProfile.daysChoices {
                let profile = UserProfile(experience: level, daysPerWeek: days)
                for day in try chooser.exercises(for: week(for: profile), request: ExerciseRequest(profile: profile)) {
                    for muscle in [MuscleGroup.quads, .chest] {
                        guard let first = day.first(where: { $0.muscle == muscle }) else { continue }
                        #expect(first.pattern.movement == .compound)
                    }
                }
            }
        }
    }

    // MARK: Wishes

    @Test func whatTheUserAsksForIsInTheWeekAndWhatIsLeftOutIsNot() throws {
        let profile = UserProfile(experience: .intermediate), days = week(for: profile)
        let plain = try chooser.exercises(for: days, request: ExerciseRequest(profile: profile)).joined().map(\.id)
        for exercise in rules.catalog.exercises
        where rules.selector.isAllowed(exercise, for: profile) && days.joined().contains(exercise.muscle) {
            let wished = PlanWishes(included: [exercise.id]), without = PlanWishes(leftOut: [exercise.id])
            #expect(
                try chooser.exercises(for: days, request: ExerciseRequest(profile: profile, wishes: wished)).joined()
                    .contains { $0.id == exercise.id }, "\(exercise.id)")
            let rest = try chooser.exercises(for: days, request: ExerciseRequest(profile: profile, wishes: without)).joined()
            #expect(!rest.contains { $0.id == exercise.id } && rest.count == plain.count)
        }
    }

    @Test func leavingOutAWholeMuscleKeepsTheMuscle() throws {
        let profile = UserProfile()
        let chest = Set(rules.catalog.exercises.filter { $0.muscle == .chest }.map(\.id))
        let request = ExerciseRequest(profile: profile, wishes: PlanWishes(leftOut: chest))
        #expect(try chooser.exercises(for: week(for: profile), request: request).allSatisfy { $0.contains { $0.muscle == .chest } })
    }

    @Test func knownExercisesStayAndAvoidedOnesGo() throws {
        let profile = UserProfile(experience: .intermediate), days = week(for: profile)
        #expect(rules.selector.isAllowed(try #require(rules.catalog["lying-leg-curl"]), for: profile))
        let known = try chooser.exercises(for: days, request: ExerciseRequest(profile: profile, known: ["lying-leg-curl"])).joined()
        #expect(known.contains { $0.id == "lying-leg-curl" } && !known.contains { $0.id == "seated-leg-curl" })
        let first = Set(try chooser.exercises(for: days, request: ExerciseRequest(profile: profile)).joined().map(\.id))
        let second = try chooser.exercises(for: days, request: ExerciseRequest(profile: profile, avoided: first)).joined()
        #expect(second.allSatisfy { !first.contains($0.id) })
    }

    // MARK: Without the model

    @MainActor @Test func theSamePersonAlwaysGetsTheSamePlan() async throws {
        let other = await TrainingPlanBuilder.withModel(rules), builder = TrainingPlanBuilder(rules: rules, chooser: chooser)
        for profile in FirstWorkoutCases.people {
            #expect(try builder.makeSchedule(for: profile) == other.makeSchedule(for: profile))
        }
    }

    @Test func withoutScoresTheChooserSaysSo() {
        let empty = ModelExerciseChooser(selector: rules.selector, scoring: MovementModelAdapter(logger: .test))
        let profile = UserProfile()
        #expect(throws: PlanError.self) {
            try TrainingPlanBuilder(rules: rules, chooser: empty).makeSchedule(for: profile)
        }
    }
}
