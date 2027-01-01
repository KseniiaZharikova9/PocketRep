import Foundation
import Testing
@testable import PocketRep

@MainActor
struct LanguageTests {
    /// Counts of the three Russian plural forms, and the ones that look like another form.
    private static let onePlural = [1, 21], fewPlural = [2, 3, 22], manyPlural = [5, 11, 12]

    @Test func everyKeyExistsInBothLanguages() throws {
        let english = CatalogText.app(.english), russian = CatalogText.app(.russian), tables = try english.tables()
        #expect(try !tables.isEmpty && tables == russian.tables())
        for table in tables {
            let keys = try english.keys(in: table)
            #expect(try !keys.isEmpty && keys == russian.keys(in: table), "\(table)")
        }
    }

    /// A plain `navigationTitle` keeps the language it was first shown in.
    @Test func everyTitleFollowsTheLanguage() throws {
        let app = ProjectFolder.app
        let files = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)).compactMap { $0 as? URL }.filter
        { $0.pathExtension == "swift" }
        let plain = try files.filter { try String(contentsOf: $0, encoding: .utf8).contains(".navigationTitle(") }.map(\.lastPathComponent)
        #expect(plain == ["ScreenTitle.swift"])
    }

    /// The history and the choice of a day use the same calendar.
    @Test(arguments: AppLanguage.allCases)
    func theCalendarFollowsTheLanguage(language: AppLanguage) {
        var expected = Calendar.current
        expected.locale = language.locale
        let calendar = Calendar.current(in: language.locale)
        #expect(calendar.standaloneWeekdaySymbols == expected.standaloneWeekdaySymbols && calendar.firstWeekday == expected.firstWeekday)
    }

    @Test func theChoiceOfTheUserIsKept() {
        let repository = FakeLanguageStore()
        let settings = LanguageService(store: repository)
        #expect(settings.current == .english && repository.saved == "en")
        settings.select(.russian)
        #expect(settings.locale.language.languageCode == .russian && repository.saved == "ru")
        #expect(LanguageService(store: repository).current == .russian)
        // Chosen in the Settings app, which also saves the region.
        #expect(LanguageService(store: FakeLanguageStore("ru-LT")).current == .russian)
        #expect(LanguageService(store: FakeLanguageStore("de-DE")).current == .english)
    }

    @Test(arguments: [("ru-RU", AppLanguage.russian), ("ru-KZ", .russian), ("en-GB", .english), ("kk-KZ", .english)])
    func theFirstLaunchFollowsThePhone(phoneLanguage: String, expected: AppLanguage) {
        #expect(LanguageService(store: FakeLanguageStore(phoneLanguage: phoneLanguage)).current == expected)
        for chosen in AppLanguage.allCases {
            #expect(LanguageService(store: FakeLanguageStore(chosen.rawValue, phoneLanguage: phoneLanguage)).current == chosen)
        }
    }

    /// The phone's own list is not a choice for this app.
    @Test func thePhoneAndTheAppAreReadApart() throws {
        let domain = "PocketRepTests.language"
        let defaults = try #require(UserDefaults(suiteName: domain))
        defaults.removePersistentDomain(forName: domain)
        defer { defaults.removePersistentDomain(forName: domain) }
        defaults.register(defaults: ["AppleLanguages": ["ru-RU"]])
        let repository = SystemLanguageStore(defaults: defaults, domain: domain)
        #expect(repository.load() == nil && repository.loadPhoneLanguage() != nil)
        LanguageService(store: repository).select(.english)
        LanguageService(store: repository).select(.russian)
        #expect(repository.load() == "ru")
    }

    /// The words around a number, without the number.
    private func words(_ count: Int, _ resource: (Int) -> LocalizedStringResource) throws -> String {
        try CatalogText.app(.russian)(resource(count)).replacing("\(count)", with: "")
    }

    /// Russian has three forms: 1 and 21 share one, 2 and 3 another, 5 and 11 the last.
    @Test func russianPlurals() throws {
        let texts: [(Int) -> LocalizedStringResource] = [
            { .programDaySummary(exercises: $0, duration: "") }, { .workoutFinishEarlyQuestion(sets: $0) }, { .dayRepsInReserve(reps: $0) },
        ]
        for text in texts {
            let forms = try [Self.onePlural, Self.fewPlural, Self.manyPlural].map { counts in Set(try counts.map { try words($0, text) }) }
            #expect(forms.allSatisfy { $0.count == 1 } && Set(forms).count == forms.count, "\(text(1).key)")
        }
        // The short word for one set is the same for one and for many.
        let short = try [Self.onePlural, Self.fewPlural, Self.manyPlural].map { counts in
            Set(try counts.map { try words($0) { .setReps(reps: $0) } })
        }
        #expect(short.allSatisfy { $0.count == 1 } && short[0] == short[2] && short[0] != short[1])
    }

    @Test(arguments: AppLanguage.allCases)
    func numbersAndUnitsFollowTheLanguage(language: AppLanguage) {
        let text = CatalogText.app(language), weight = 22.5, count = 8
        let shown = Units.weight(weight, locale: text.locale)
        #expect(shown.contains(weight.formatted(.number.locale(text.locale))) && shown.contains(text.symbol(UnitMass.kilograms)))
        let set = SetText(load: .barbell, isTimed: false, locale: text.locale)
        #expect(set.line(count: count, weightKg: weight).hasPrefix(shown) && set.line(count: count, weightKg: weight).contains("\(count)"))
        #expect(!set.spoken(count: count, weightKg: weight).contains(shown))
    }

    @Test func theUnitsDifferBetweenTheLanguages() {
        let units: [(Locale) -> String] = [
            { Units.weight(1, locale: $0) }, { Units.minutes(1, locale: $0) }, { Units.seconds(1, locale: $0) },
            { Units.centimeters(1, locale: $0) }, { Units.speed(1, locale: $0) },
        ]
        for unit in units { #expect(unit(AppLanguage.english.locale) != unit(AppLanguage.russian.locale)) }
    }

    /// Only ids are saved, so the same data reads in both languages.
    @Test func aSavedPlanAndAnOpenWorkoutSwitchLanguage() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory()
        let user = try await TrainingScenario(repository: repository)
        let workout = try user.open()
        for _ in 0..<2 { workout.completeSet() }
        let rest = try #require(workout.restEndsAt)
        await user.store.finishSaving()
        user.alerts.cancel()
        user.workoutCoordinator.languageChanged()
        #expect(user.alerts.scheduled == rest)
        #expect(workout.current?.doneCount == 1)
        let name = try #require(workout.current).exercise.name
        #expect(name.key == LocalizedStringResource.Exercises.legPressName.key)
        let names = try AppLanguage.allCases.map { try CatalogText.app($0)(name) }
        #expect(Set(names).count == names.count)
        for saved in [try JSONEncoder().encode(user.store.plan), try JSONEncoder().encode(user.store.draft)].map({
            String(decoding: $0, as: UTF8.self)
        }) {
            #expect(saved.contains("leg-press") && names.allSatisfy { !saved.contains($0) })
        }
    }
}
