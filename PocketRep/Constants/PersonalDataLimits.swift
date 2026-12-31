/// Which answers the app accepts, and the ones the first form starts with.
enum PersonalDataLimits {
    static let ageInYears = 18...90
    static let weightInKg = 35.0...250.0
    static let heightInCm = 130.0...220.0
    static let trainingDaysPerWeek = 2...5

    static let suggestedAgeInYears = 30
    static let suggestedWeightInKg = 70.0
    static let suggestedHeightInCm = 170.0
    static let suggestedTrainingDaysPerWeek = 3
}
