import Foundation
import Testing
@testable import PocketRep

/// The first weights of StartingWeights.json.
struct StartingWeightTableTests {
    typealias Person = StartingWeightTable.Person
    private let table: StartingWeightTable
    private let catalog: ExerciseCatalog
    private let workoutBuilder: NextWorkoutBuilder

    init() throws {
        table = try .test()
        catalog = try .test()
        workoutBuilder = try .test()
    }

    private var loaded: [Exercise] { catalog.exercises.filter { $0.role != .archived && $0.usesWeight } }

    private func suggest(
        _ exercise: Exercise, _ plan: TrainingPlan, history: [WorkoutLog] = [], loadReduction: LoadReduction? = nil, now: Date = .now
    ) -> WeightSuggestion {
        let item = PlannedExercise(exerciseID: exercise.id, sets: 2, target: 8...12, restSeconds: 90, repsInReserve: 2)
        return workoutBuilder.weightSuggestion(
            for: item, exercise: exercise, plan: plan, history: history, loadReduction: loadReduction, now: now)
    }

    @Test func theFileFitsTheCatalog() {
        #expect(table.issues(in: catalog) == [.archived("dumbbell-floor-press")])
        #expect(loaded.count == 48)
    }

    @Test(arguments: try WeightExample.all())
    func knownPeopleGetTheKnownWeights(example: WeightExample) throws {
        let person = try example.tablePerson()
        #expect(!example.weightsKg.isEmpty)
        for (exercise, expected) in example.weightsKg { #expect(table.weight(for: exercise, person: person) == expected, "\(exercise)") }
    }

    /// Also with answers missing, which means the more careful value.
    @Test func everyLoadedExerciseHasANumberForEveryone() throws {
        for exercise in loaded {
            let row = try #require(table.row(exercise.id)), sides = exercise.load.rules.entry == .perSide ? 2.0 : 1
            for sex in [Sex?.none, .female, .male] {
                for experience in [Experience?.none, .beginner, .intermediate, .advanced] {
                    for age in [Int?.none, 18, 49, 50, 64, 65, 90] {
                        for weight in [Double?.none, 35, 60, 80, 120, 250] {
                            let person = Person(sex: sex, experience: experience, age: age, bodyWeightKg: weight)
                            let kg = try #require(table.weight(for: exercise.id, person: person), "\(exercise.id)")
                            if exercise.load == .assistance {
                                #expect(kg >= 0 && kg <= (weight ?? 80) * 0.85 && kg.truncatingRemainder(dividingBy: 5) == 0)
                            } else {
                                #expect(
                                    kg >= (row.lowestResult ?? 0) * sides && kg <= (row.highestResult ?? 0) * sides, "\(exercise.id) \(kg)")
                                if exercise.equipment == .dumbbells {
                                    #expect(kg >= 2 && (kg <= 10 || kg.truncatingRemainder(dividingBy: 2) == 0))
                                }
                            }
                        }
                    }
                }
            }
            let nobody = table.weight(for: exercise.id, person: Person())
            #expect(
                nobody == table.weight(for: exercise.id, person: Person(sex: .female, experience: .beginner, age: 30, bodyWeightKg: 68)))
        }
    }

    /// Older never means heavier, and more experience never means lighter.
    @Test func ageAndExperiencePointTheRightWay() throws {
        for exercise in loaded {
            for sex in Sex.allCases {
                let help = exercise.load == .assistance
                func kg(_ experience: Experience, _ age: Int) throws -> Double {
                    let kg = try #require(
                        table.weight(for: exercise.id, person: Person(sex: sex, experience: experience, age: age, bodyWeightKg: 75)))
                    return help ? -kg : kg
                }
                for level in Experience.allCases {
                    #expect(try kg(level, 30) >= kg(level, 55) && kg(level, 55) >= kg(level, 70), "\(exercise.id)")
                }
                #expect(try kg(.beginner, 30) <= kg(.intermediate, 30) && kg(.intermediate, 30) <= kg(.advanced, 30))
            }
        }
    }

    /// Easing never makes a first try harder, and a lighter workout of the assisted machines means more help.
    @Test func easingNeverRaisesTheLoad() throws {
        let reasons: [LoadReduction.Reason] = [
            .lighter, .mildCold, .afterIllness, .tired, .lighterWeek, .twoWeeksOff, .fourWeeksOff, .eightWeeksOff, .halfYearOff,
        ]
        for sex in Sex.allCases {
            for age in [25, 55, 70] {
                let plan = try TrainingPlan.sample(UserProfile(age: age, weightKg: 75, sex: sex))
                for exercise in loaded {
                    let usual = try #require(suggest(exercise, plan).weightKg), help = exercise.load == .assistance
                    let log = WorkoutLog(
                        position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: .now, finishedAt: .now,
                        exercises: [
                            ExerciseLog(
                                exerciseID: exercise.id, sets: [SetLog(count: 8, weightKg: usual), SetLog(count: 8, weightKg: usual)])
                        ])
                    for reason in reasons {
                        for history in [[], [log]] {
                            let eased = try #require(
                                suggest(exercise, plan, history: history, loadReduction: LoadReduction(reason: reason, loadShare: 0.8))
                                    .weightKg)
                            #expect(help ? eased >= usual : eased <= usual, "\(exercise.id) \(reason)")
                        }
                    }
                    if help {
                        #expect(try #require(suggest(exercise, plan, loadReduction: LoadReduction(reason: .lighter)).weightKg) > usual)
                    }
                }
            }
        }
    }

    @Test func aRecordedWeightWinsAndIsTheLimitAfterHalfAYear() throws {
        let plan = try TrainingPlan.sample(), press = try #require(catalog["leg-press"]), start = Date(timeIntervalSince1970: 1_700_000_000)
        func log(_ kg: Double) -> WorkoutLog {
            WorkoutLog(
                position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: start, finishedAt: start,
                exercises: [ExerciseLog(exerciseID: press.id, sets: [SetLog(count: 8, weightKg: kg), SetLog(count: 8, weightKg: kg)])])
        }
        let soon = start.addingTimeInterval(3 * 86_400), late = start.addingTimeInterval(300 * 86_400)
        #expect(suggest(press, plan).weightKg == 40)
        #expect(suggest(press, plan, history: [log(25)], now: soon).weightKg == 25)
        #expect(suggest(press, plan, history: [log(90)], now: soon).weightKg == 90)
        let again = suggest(press, plan, history: [log(25)], now: late)
        #expect(again.weightKg == 25 && again.reason == .firstTime)
        #expect(suggest(press, plan, history: [log(90)], now: late).weightKg == 40)
    }

    @Test func aProtectedKneeGetsTheLowestLegPress() throws {
        let press = try #require(catalog["leg-press"])
        for experience in Experience.allCases {
            let plan = try TrainingPlan.sample(UserProfile(sex: .male, experience: experience, limitations: [.knee]))
            #expect(suggest(press, plan).weightKg == 25)
        }
    }

    /// Every number comes with its kind, in both languages, and no text falls back to words like "light plate".
    @Test func everyFirstWeightIsWrittenWithItsNumber() throws {
        for language in AppLanguage.allCases {
            let shown = CatalogText.app(language), locale = language.locale, plan = try TrainingPlan.sample()
            for exercise in loaded {
                let weightSuggestion = suggest(exercise, plan), text = LoadText(load: exercise.load, locale: locale)
                let line = try shown(weightSuggestion.text(for: exercise, locale: locale))
                #expect(line.contains(text.value(weightSuggestion.weightKg)), "\(exercise.id) \(line)")
                #expect(try !shown(text.firstTitle).isEmpty)
            }
            for note in LoadNote.allCases { #expect(try !shown(note.text).isEmpty) }
        }
        let press = try #require(catalog["machine-chest-press"]), man = try TrainingPlan.sample(UserProfile(weightKg: 80, sex: .male))
        let text = CatalogText.app(.english), first = suggest(press, man)
        let weight = Units.kilograms(try #require(first.weightKg), locale: text.locale)
        #expect(try text(first.text(for: press, locale: text.locale)) == text(.progressionStartStack(weight: weight)))
    }

    @Test func aBadTableIsRefused() throws {
        let url = try #require(Bundle.main.url(forResource: ResourceNames.startingWeights, withExtension: "json"))
        let good = try String(contentsOf: url, encoding: .utf8)
        for (old, new) in [
            (#""beginner": 60, "intermediate": 100"#, #""beginner": 160, "intermediate": 100"#), (#""factor": 0.9"#, #""factor": 1.2"#),
            (#""highestResult": 155"#, #""highestResult": 100"#), (#""exercise": "hack-squat""#, #""exercise": "leg-press""#),
            (#""stack": {"stepKg": 5"#, #""stack": {"stepKg": 0"#),
        ] {
            #expect(good.contains(old))
            #expect(throws: DecodingError.self) {
                try JSONFileLoader<StartingWeightTable>.decode(Data(good.replacing(old, with: new).utf8))
            }
        }
    }
}
