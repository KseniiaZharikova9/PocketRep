import Foundation

enum Sex: String, Codable, CaseIterable, Sendable { case female, male }

enum Goal: String, Codable, CaseIterable, Sendable {
    case muscle, strength, technique

    /// Earlier versions had a general health goal. Its training numbers live on in `technique`.
    private static let renamed = ["health": technique]

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let name = try container.decode(String.self)
        guard let goal = Goal(rawValue: name) ?? Self.renamed[name] else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown goal")
        }
        self = goal
    }
}

enum Experience: Int, Codable, CaseIterable, Comparable, Sendable {
    case beginner, intermediate, advanced

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

enum Equipment: String, Codable, CaseIterable, Sendable {
    case barbell, dumbbells, machine, cable, bodyweight

    /// The last one is planned first. Beginners start with machines, cables and light dumbbells.
    enum PlanningPriority: Int, Sendable { case lowest, low, high, highest }

    func planningPriority(for experience: Experience) -> PlanningPriority {
        switch self {
        case .machine, .cable: experience == .beginner ? .high : .low
        case .dumbbells: .high
        case .barbell: experience == .beginner ? .low : .highest
        case .bodyweight: .lowest
        }
    }
}

enum Limitation: String, Codable, CaseIterable, Sendable { case knee, lowerBack, shoulder }

/// The app plans for an ordinary gym, so it does not ask about equipment. Older saved profiles still have an answer, which is ignored.
struct UserProfile: Codable, Hashable, Sendable {
    var age = PersonalDataLimits.suggestedAgeInYears
    var weightKg = PersonalDataLimits.suggestedWeightInKg
    var heightCm = PersonalDataLimits.suggestedHeightInCm
    var sex = Sex.female
    var goal = Goal.technique
    var experience = Experience.beginner
    var daysPerWeek = PersonalDataLimits.suggestedTrainingDaysPerWeek
    var limitations: Set<Limitation> = []
    /// Nil when the app chooses.
    var preferredSplit: TrainingSplit?
    /// From this day a year is added every year. Nil when the age was entered before the first workout and the day was not noted.
    var ageCheckedAt: Date?
    /// Only in profiles from when the app asked for the year of birth.
    private(set) var birthYear: Int?
    /// When the body weight was last entered or confirmed. Nil when that was before the first workout.
    var weightCheckedAt: Date?
    /// Of the plates and dumbbells in the user's gym. Nil in older profiles, which means kilograms.
    var gymUnit: WeightUnit?

    var weightUnit: WeightUnit { gymUnit ?? .kilograms }
}

extension UserProfile {
    /// Whole units offered as choices.
    static let daysChoices = Array(PersonalDataLimits.trainingDaysPerWeek)
    static let ageChoices = Array(PersonalDataLimits.ageInYears)
    static let weightChoices = Array(
        stride(from: PersonalDataLimits.weightInKg.lowerBound, through: PersonalDataLimits.weightInKg.upperBound, by: 1))
    static func weightChoices(in unit: WeightUnit) -> [Double] {
        guard unit == .pounds else { return weightChoices }
        let limits = PersonalDataLimits.weightInKg
        return stride(
            from: unit.value(ofKilograms: limits.lowerBound).rounded(.up), through: unit.value(ofKilograms: limits.upperBound), by: 1
        ).map(unit.inKilograms)
    }

    static let heightChoices = Array(
        stride(from: PersonalDataLimits.heightInCm.lowerBound, through: PersonalDataLimits.heightInCm.upperBound, by: 1))

    private static let calendar = Calendar(identifier: .gregorian)

    /// - Parameter year: of birth, as the app asked for it earlier.
    static func age(bornIn year: Int, on date: Date) -> Int {
        (calendar.component(.year, from: date) - year).clamped(to: PersonalDataLimits.ageInYears)
    }

    /// The age on a later day. `age` is what the rules use, and only changes together with the plan.
    /// - Parameter firstDay: counts when the day the age was entered is not known.
    func age(on date: Date, countedFrom firstDay: Date) -> Int {
        if let birthYear { return Self.age(bornIn: birthYear, on: date) }
        let start = Self.calendar.startOfDay(for: ageCheckedAt ?? firstDay)
        let years = Self.calendar.dateComponents([.year], from: start, to: date).year ?? 0
        return (age + max(years, 0)).clamped(to: PersonalDataLimits.ageInYears)
    }

    mutating func setAge(_ years: Int, on date: Date) { (age, ageCheckedAt, birthYear) = (years, date, nil) }

    /// Keeps the day of the year on which the age grows.
    mutating func growOlder(on date: Date, countedFrom firstDay: Date) {
        let years = age(on: date, countedFrom: firstDay), start = ageCheckedAt ?? firstDay
        if birthYear == nil { ageCheckedAt = Self.calendar.date(byAdding: .year, value: years - age, to: start) ?? start }
        age = years
    }

    mutating func setWeight(_ weight: Double, on date: Date) { (weightKg, weightCheckedAt) = (weight, date) }

    var split: TrainingSplit {
        let choices = TrainingSplit.choices(daysPerWeek: daysPerWeek)
        return preferredSplit.flatMap { choices.contains($0) ? $0 : nil } ?? .recommended(daysPerWeek: daysPerWeek)
    }

    var isWithinSupportedRange: Bool {
        PersonalDataLimits.ageInYears.contains(age)
            && PersonalDataLimits.weightInKg.contains(weightKg)
            && PersonalDataLimits.heightInCm.contains(heightCm)
            && PersonalDataLimits.trainingDaysPerWeek.contains(daysPerWeek)
    }
}
