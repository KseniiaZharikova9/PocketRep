import SwiftUI

/// Quick entry: the next workout as planned, on the day it was done.
struct LogForgottenWorkoutView: View {
    let store: TrainingStore
    let workoutCoordinator: WorkoutCoordinator
    @State private var date: Date?
    @State private var isSaving = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            CardScreen {
                if let day = store.progress.nextDay {
                    Text(.programDayHeading(day: day.id, focus: day.focus.title.string(in: locale))).font(Typography.cardTitle)
                    Note(text: .forgottenHelp)
                    DatePicker(
                        selection: Binding {
                            date ?? workoutCoordinator.now()
                        } set: {
                            date = $0
                        }, in: range, displayedComponents: .date
                    ) { Text(.forgottenDate) }
                    .datePickerStyle(.graphical)
                    .environment(\.calendar, .current(in: locale))
                    .card()
                }
            }
            .bottomAction {
                if let day = store.progress.nextDay {
                    Button(.forgottenSave) { save(day) }.primaryActionStyle().disabled(isSaving)
                }
            }
            .screenTitle(.forgottenTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.guideClose, systemImage: Icon.close) { dismiss() }
                }
            }
        }
    }

    /// After the last logged workout, so the order of the workouts stays true.
    private var range: ClosedRange<Date> {
        let now = workoutCoordinator.now()
        return min(store.workouts.first?.finishedAt ?? .distantPast, now)...now
    }

    private func save(_ day: TrainingDay) {
        isSaving = true
        Task {
            // A second later than the last one, because workouts are told apart by their time.
            let earliest = range.lowerBound.addingTimeInterval(1)
            let saved = await workoutCoordinator.logForgotten(day, on: max(date ?? workoutCoordinator.now(), earliest))
            isSaving = false
            if saved { dismiss() }
        }
    }
}
