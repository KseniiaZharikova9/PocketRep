import SwiftUI

/// Every set as it was done.
struct DoneSetList: View {
    let sets: [WorkoutLog.DoneSet]
    let exercise: Exercise
    @Environment(\.locale) private var locale

    var body: some View {
        let text = SetText(exercise, locale: locale)
        ForEach(sets) { set in
            SetRow(name: SetText.name(number: set.number, isWarmUp: set.isWarmUp), text: text.line(set.log), spoken: text.spoken(set.log))
        }
    }
}
