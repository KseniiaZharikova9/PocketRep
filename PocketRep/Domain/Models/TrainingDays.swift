import Foundation

/// Why the chosen weekdays do not give a plan.
enum TrainingDaysProblem: Sendable { case tooFew, tooMany }

/// The weekdays the user trains on. Their number is the number of workouts in a week of the plan.
extension Set<Weekday> {
    static let suggestedTrainingDays: Self = [.monday, .wednesday, .friday]

    var trainingDaysProblem: TrainingDaysProblem? {
        let allowed = PersonalDataLimits.trainingDaysPerWeek
        if count < allowed.lowerBound { return .tooFew }
        return count > allowed.upperBound ? .tooMany : nil
    }
}
