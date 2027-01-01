import Foundation
import Testing
@testable import PocketRep

@MainActor
struct WeightUnitTests {
    private final class FakeUnitStore: WeightUnitStoring {
        private(set) var saved: WeightUnit
        init(_ saved: WeightUnit) { self.saved = saved }
        func load() -> WeightUnit { saved }
        func save(_ unit: WeightUnit) { saved = unit }
    }

    @Test func everyPoundComesBackAsTheSameNumber() {
        for pounds in 1...1000 {
            let weight = WeightUnit.pounds.inKilograms(Double(pounds))
            #expect(WeightUnit.pounds.isMarked(weight) && WeightUnit.pounds.exact(weight) == weight)
            #expect(WeightUnit.pounds.value(ofKilograms: weight).rounded() == Double(pounds))
        }
        #expect(!WeightUnit.pounds.isMarked(20) && WeightUnit.kilograms.isMarked(20))
    }

    @Test(arguments: AppLanguage.allCases)
    func theUnitTravelsWithTheLanguage(language: AppLanguage) {
        let store = FakeUnitStore(.kilograms), settings = LanguageService(store: FakeLanguageStore(language.rawValue), units: store)
        #expect(settings.locale.weightUnit == .kilograms)
        settings.select(.pounds)
        #expect(store.saved == .pounds && settings.locale.weightUnit == .pounds)
        #expect(settings.locale.language.languageCode == language.locale.language.languageCode)
        let text = Units.weight(WeightUnit.pounds.inKilograms(45), locale: settings.locale)
        #expect(text.contains("45") && text != Units.weight(45, locale: language.locale))
    }

    /// A gym with pounds has no plates in kilograms.
    @Test func everySuggestionIsOnThePlatesOfTheGym() async throws {
        var profile = UserProfile(experience: .intermediate)
        profile.gymUnit = .pounds
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory(), plan: try .sample(profile))
        for _ in 0..<4 {
            let workout = try await user.train(spare: .two)
            let weights = workout.entries.flatMap(\.sets).compactMap(\.weightKg)
            #expect(!weights.isEmpty && weights.allSatisfy(WeightUnit.pounds.isMarked), "\(weights)")
        }
    }

    @Test func changingTheUnitKeepsTheResults() async throws {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        _ = try await user.train()
        let before = user.store.workouts
        await user.store.setWeightUnit(.pounds)
        #expect(user.store.plan.profile.weightUnit == .pounds && user.store.workouts == before)
        let weights = try user.open().entries.flatMap(\.sets).compactMap(\.weightKg)
        #expect(weights.allSatisfy(WeightUnit.pounds.isMarked), "\(weights)")
    }

    @Test func bodyWeightsCanBeChosenInPounds() throws {
        let choices = UserProfile.weightChoices(in: .pounds), limits = PersonalDataLimits.weightInKg
        #expect(choices.allSatisfy(limits.contains) && Set(choices).count == choices.count)
        #expect(UserProfile.weightChoices(in: .kilograms) == UserProfile.weightChoices)
    }
}
