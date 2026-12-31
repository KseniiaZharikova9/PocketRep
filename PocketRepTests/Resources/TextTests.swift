import Foundation
import Testing
@testable import PocketRep

struct TextTests {
    private func expectText(_ resource: LocalizedStringResource) {
        for language in AppLanguage.allCases {
            #expect(throws: Never.self) { try #require(!CatalogText.app(language)(resource).isEmpty, "\(resource.key)") }
        }
    }

    @Test func everyExerciseHasANameAndACue() throws {
        let catalog = try ExerciseCatalog.test()
        for exercise in catalog.exercises + catalog.archivedIDs.compactMap({ catalog[$0] }) {
            expectText(exercise.name)
            guard exercise.role != .archived else { continue }
            expectText(try #require(exercise.cue))
            if exercise.care != nil { expectText(exercise.careText) }
            for text in exercise.steps + [exercise.commonMistake, exercise.stopWhen] { expectText(text) }
            #expect(exercise.steps.count >= 4 && exercise.technique?.sources.isEmpty == false)
        }
    }

    @Test func everyChoiceHasATitle() {
        let titles =
            Sex.allCases.map(\.title) + Goal.allCases.map(\.title) + Experience.allCases.map(\.title)
            + Equipment.allCases.map(\.title) + Limitation.allCases.map(\.title) + MuscleGroup.allCases.map(\.title)
            + OnboardingStep.allCases.map(\.title) + AdjustTopic.allCases.map(\.title) + AdjustNote.samples.map(\.text)
            + LoadReduction.Reason.allCases.map(\.text) + [AdjustOption.skip(""), .lighten("")].map(\.title)
            + CoveredMuscle.allCases.map(\.title) + [
                .changeWhyHurts, .changeWhyProtected, .changeWhyEmphasize, .changeWhyGoal, .changeWhyExperience, .changeWhyDays,
                .changeWhySplit, .changeMusclesTwice,
            ]
            + [NewBlockOffer.ExerciseOffer.Reason.standstillAgain, .noHelpNeeded, .heaviestSetting, .variety].map(\.text)
            + WeightSuggestion.Reason.allCases.map(\.text) + [DayFocus.fullBody, .upperBody, .lowerBody].map(\.title)
        titles.forEach(expectText)
    }

    @Test func everyErrorHasAMessage() throws {
        let text = CatalogText.app(.english)
        let schedule: [PlanError] = [.profileOutOfRange, .noSafeExercise(.back), .unsafePlan([]), .generationFailed]
        (schedule.map { $0.message(in: text.locale) } + AppError.allCases.map(\.message)).forEach(expectText)
        #expect(try text(PlanError.noSafeExercise(.back).message(in: text.locale)).contains(text(MuscleGroup.back.title)))
    }

    /// Every value a sentence is given is in it.
    @Test(arguments: AppLanguage.allCases)
    func sentencesNameTheirValues(language: AppLanguage) throws {
        let text = CatalogText.app(language), locale = text.locale
        let duration = Units.minutes(34, locale: locale), seconds = Units.seconds(40, locale: locale),
            focus = try text(DayFocus.fullBody.title)
        let sentences: [(text: LocalizedStringResource, values: [String])] = [
            (.programDayHeading(day: 1, focus: focus), ["1", focus]),
            (.programDaySummary(exercises: 6, duration: duration), ["6", duration]),
            (.programDaySummary(exercises: 1, duration: duration), ["1", duration]),
            (.setLine(weight: seconds, count: duration), [seconds, duration]),
            (.setReps(reps: 12), ["12"]),
            (.onboardingProgress(step: 1, total: 3), ["1", "3"]),
            (.dayRepsInReserve(reps: 3), ["3"]),
            (.newBlockWhyLighter(weeks: 7), ["7"]),
            (.newBlockWhySwap(weeks: 9), ["9"]),
            (NewBlockOffer.LevelOffer(next: .intermediate, months: 3).question, ["3"]),
            (NewBlockOffer.LevelOffer(next: .advanced, months: 12).question, ["12"]),
            (.changeLighterStart(exercise: focus, weight: seconds), [focus, seconds]),
            (.machineHeaviest(weight: seconds), [seconds]),
            (.bodyWeightQuestion(weight: seconds), [seconds]),
        ]
        for sentence in sentences {
            let shown = try text(sentence.text)
            #expect(sentence.values.allSatisfy(shown.contains), "\(sentence.text.key)")
        }
    }
}
