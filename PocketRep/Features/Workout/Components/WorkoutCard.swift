import SwiftUI

/// The one light card of the workout, under the list of sets: the set to do or the question about the last one.
struct WorkoutCard: View {
    let model: WorkoutViewModel
    let entry: WorkoutEntry

    var body: some View {
        if model.canBringBackMark || ![.nothing, .next, .finish].contains(model.panel) {
            VStack(alignment: .leading, spacing: Spacing.large) {
                if model.canBringBackMark { UnmarkedRow(onBringBack: model.bringBackMark) }
                switch model.panel {
                case .set: if let set = model.currentSet { CurrentSetCard(model: model, entry: entry, set: set) }
                case .firstSetQuestion: FirstSetQuestion(onAnswer: model.answer)
                case .repsInReserveQuestion: RepsInReserveQuestion(onAnswer: model.answer)
                case .nothing, .next, .finish: EmptyView()
                }
            }
            .card(.focus)
        }
    }
}

/// Shown after a mark was taken off, until the next tap on something else.
private struct UnmarkedRow: View {
    let onBringBack: () -> Void

    var body: some View {
        HStack(spacing: Spacing.small) {
            Text(.workoutMarkRemoved).font(Typography.rowDetail).captionColor().frame(maxWidth: .infinity, alignment: .leading)
            Button(.workoutMarkBringBack, action: onBringBack).focusCardSmallActionStyle().elementID(.bringBackMark)
        }
    }
}
