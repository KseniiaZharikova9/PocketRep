import SwiftUI

/// On which weekdays the user trains. The number of workouts a week follows from it, so nobody is asked twice.
struct TrainingDaysQuestion: View {
    let days: Set<Weekday>
    /// How many workouts the plan has now, when no days were chosen for them yet.
    var workoutsWithoutDays: Int?
    let onTap: (Weekday) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        CardSection(title: .reminderDays) {
            ChipGroup(
                options: Weekday.inOrder(of: .current(in: locale)), title: \.title, isSelected: days.contains,
                elementID: { .weekday($0.rawValue) }, onTap: onTap)
            if let workoutsWithoutDays {
                Note(text: .trainingDaysNotChosen(workouts: workoutsWithoutDays))
            } else {
                switch days.trainingDaysProblem {
                case .tooFew: ErrorNote(text: .trainingDaysTooFew(days: PersonalDataLimits.trainingDaysPerWeek.lowerBound))
                case .tooMany: ErrorNote(text: .trainingDaysTooMany(days: PersonalDataLimits.trainingDaysPerWeek.upperBound))
                case nil: Note(text: .trainingDaysHelp)
                }
            }
        }
    }
}
