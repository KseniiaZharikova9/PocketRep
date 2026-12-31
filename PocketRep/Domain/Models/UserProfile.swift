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
    /// Nil in profiles from when the app asked for the age.
    var birthYear: Int?
    /// When the body weight was last entered or confirmed. Nil when that was before the first workout.
    var weightCheckedAt: Date?
}

extension UserProfile {
    /// Whole units offered as choices.
    static let daysChoices = Array(PersonalDataLimits.trainingDaysPerWeek)
    static let ageChoices = Array(PersonalDataLimits.ageInYears)
    static func birthYearChoices(on date: Date) -> [Int] {
        let year = year(of: date)
        return Array(year - PersonalDataLimits.ageInYears.upperBound...year - PersonalDataLimits.ageInYears.lowerBound)
    }
    static let weightChoices = Array(
        stride(from: PersonalDataLimits.weightInKg.lowerBound, through: PersonalDataLimits.weightInKg.upperBound, by: 1))
    static let heightChoices = Array(
        stride(from: PersonalDataLimits.heightInCm.lowerBound, through: PersonalDataLimits.heightInCm.upperBound, by: 1))

    private static func year(of date: Date) -> Int { Calendar(identifier: .gregorian).component(.year, from: date) }

    /// - Parameter date: when the age was entered. The year can be off by one, because the birthday is not known.
    func birthYear(ifAgeIsFrom date: Date) -> Int { birthYear ?? Self.year(of: date) - age }

    /// The age is what the rules use. It only changes together with the plan.
    mutating func setBirthYear(_ year: Int, on date: Date) {
        birthYear = year
        age = (Self.year(of: date) - year).clamped(to: PersonalDataLimits.ageInYears)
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
