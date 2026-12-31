import Foundation
import Testing
@testable import PocketRep

struct StartingWeightAdvisorTests {
    private static let profiles: [(String, UserProfile)] = [
        ("small beginner, woman 45 kg", UserProfile(age: 25, weightKg: 45, heightCm: 155, sex: .female, experience: .beginner)),
        ("average beginner, woman 70 kg", UserProfile()),
        ("older beginner, woman 72, 65 kg", UserProfile(age: 72, weightKg: 65, heightCm: 160, sex: .female, experience: .beginner)),
        ("older beginner, man 70, 80 kg", UserProfile(age: 70, weightKg: 80, heightCm: 175, sex: .male, experience: .beginner)),
        ("average beginner, man 80 kg", UserProfile(age: 30, weightKg: 80, heightCm: 180, sex: .male, experience: .beginner)),
        (
            "intermediate with a barbell, man 80 kg",
            UserProfile(age: 30, weightKg: 80, heightCm: 180, sex: .male, goal: .strength, experience: .intermediate)
        ),
    ]

    @Test(arguments: [2.0, 5, 9, 10, 14, 20, 32, 60, 100, 147.5], FirstSetAnswer.allCases)
    func noAnswerRaisesTheWeightByMoreThanTenPercent(weight: Double, answer: FirstSetAnswer) throws {
        let advisor = try NextWorkoutBuilder.test().starting
        for load in LoadType.allCases where load != .bodyweight && !load.rules.isMachine {
            let before = SetLog(count: 8, weightKg: weight)
            let after = try #require(advisor.adjust(before, answer: answer, steps: WeightSteps(load)).weightKg)
            #expect(after <= weight * 1.1 + 0.001 || weight < (load.rules.lightestKg ?? 0))
            switch answer {
            case .zeroToOne: #expect(after < weight || !WeightSteps(load).canGetEasier(from: weight))
            case .twoToThree: #expect(after == weight)
            case .fourToFive, .sixOrMore: #expect(after >= weight)
            }
        }
    }

    /// The same people with a barbell, as beginners and with some experience.
    @Test func noBarbellExerciseStartsWithABarThatIsTooHeavy() throws {
        let rules = try TrainingRules.test()
        let bars = (try ExerciseCatalog.test()).exercises.filter { $0.load == .barbell }
        #expect(bars.count == 8)
        for (name, person) in Self.profiles {
            for experience in [Experience.beginner, .intermediate] {
                var profile = person
                profile.experience = experience
                let shown = bars.map { bar in
                    let light = rules.starting.firstWeight(for: bar, profile: profile, stepKg: nil) ?? 0
                    guard rules.selector.isAllowed(bar, for: profile) else {
                        let other = rules.selector.candidates(for: bar.muscle, profile: profile).first
                        #expect(other != nil && other?.equipment != .barbell)
                        return "\(bar.id) \(light.formatted()) > \(other?.id ?? "nothing")"
                    }
                    #expect(light >= 22.5)
                    #expect(
                        rules.starting.adjust(SetLog(count: 5, weightKg: light), answer: .zeroToOne, steps: WeightSteps(.barbell)).weightKg
                            ?? 0 < light)
                    return "\(bar.id) \(light.formatted()) BAR"
                }
                print("BARS \(name) \(experience): \(shown.joined(separator: ", ")) .")
            }
        }
    }

    @Test func aSavedPlanLosesTheHeavyBarButNotAnExerciseWithResults() throws {
        let editor = TrainingPlanEditor(rules: try .test())
        let profile = UserProfile(age: 72, weightKg: 65, heightCm: 160, sex: .female, experience: .intermediate)
        let items = ["bench-press", "barbell-row", "dumbbell-bench-press"].map {
            PlannedExercise(exerciseID: $0, sets: 3, target: 8...12, restSeconds: 90, repsInReserve: 3)
        }
        let old = TrainingPlan(
            profile: profile, schedule: WeekSchedule(days: [1, 2, 3].map { TrainingDay(id: $0, focus: .fullBody, exercises: items) }),
            block: 4)
        let new = editor.updated(old, keeping: ["barbell-row"])
        for day in new.schedule.days {
            let ids = day.exercises.map(\.exerciseID)
            #expect(ids.count == 3 && Set(ids).count == 3)
            #expect(!ids.contains("bench-press") && ids.contains("barbell-row") && ids.contains("dumbbell-bench-press"))
        }
        #expect(new.block == 4 && editor.updated(new, keeping: ["barbell-row"]) == new)
    }

    @Test func aBadFileIsATypedErrorAndTheFallbackIsMoreCareful() throws {
        #expect(throws: JSONFileError.missing("NoSuchRules")) { try JSONFileLoader<StartingWeightRules>(name: "NoSuchRules").load() }
        let unsafe = Data(
            #"{"version":1,"barbellOffer":{"shareOfEmptyBar":0.5,"sessions":2,"shareOfEstimate":0.7,"source":"x"},"afterFirstSet":[]}"#.utf8
        )
        #expect(throws: DecodingError.self) { try JSONFileLoader<StartingWeightRules>.decode(unsafe) }
        let careful = StartingWeightAdvisor(rules: .careful, table: nil)
        func first(_ id: Exercise.ID) throws -> Double? {
            careful.firstWeight(for: try #require(try ExerciseCatalog.test()[id]), profile: UserProfile(), stepKg: nil)
        }
        #expect(
            try first("dumbbell-curl") == 2 && first("leg-press") == 5 && first("hack-squat") == 0 && first("back-squat") == 10
                && first("assisted-dip") == 55)
        #expect(careful.adjust(SetLog(count: 8, weightKg: 20), answer: .sixOrMore, steps: WeightSteps(.dumbbells)).weightKg == 20)
    }
}
