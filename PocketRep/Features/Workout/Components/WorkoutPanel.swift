import SwiftUI

/// The one light card of the workout, always in the same place. It shows only what is needed now: a set, the rest or a question.
struct WorkoutPanel: View {
    let model: WorkoutViewModel
    let onFinish: () -> Void

    var body: some View {
        if model.walk == nil, let entry = model.current {
            VStack(alignment: .leading, spacing: Spacing.large) {
                if let end = model.restEndsAt {
                    RestTimerView(
                        end: end, pausedAt: model.pausedAt, onExtend: model.extendRest, onSkip: model.endRest, onEnd: model.restIsOver)
                }
                if model.canBringBackMark { UnmarkedRow(onBringBack: model.bringBackMark) }
                switch model.panel {
                case .nothing: EmptyView()
                case .set: if let set = model.currentSet { CurrentSetPanel(model: model, entry: entry, set: set) }
                case .firstSetQuestion: FirstSetQuestion(onAnswer: model.answer)
                case .repsInReserveQuestion: RepsInReserveQuestion(onAnswer: model.answer)
                case .next: Button(.workoutNext, action: model.goToNext).focusCardActionStyle().elementID(.nextExercise)
                case .finish:
                    Button(.workoutFinish, action: onFinish).focusCardActionStyle().disabled(model.isSaving).elementID(.finishWorkout)
                }
                // The question can be left out, so the way on is there too.
                if model.panel == .repsInReserveQuestion, entry.isDone { goOn }
            }
            .card(.focus)
            .modifier(SteadyHeight(exercise: model.index))
        }
    }

    @ViewBuilder private var goOn: some View {
        if model.nextIndex == nil {
            Button(.workoutFinish, action: onFinish).focusCardActionStyle().disabled(model.isSaving).elementID(.finishWorkout)
        } else {
            Button(.workoutNext, action: model.goToNext).focusCardActionStyle().elementID(.nextExercise)
        }
    }
}

/// Keeps the room of the tallest panel until the next exercise. When the rest ends by itself and its row goes away, a page that is
/// scrolled to its end would otherwise move under the finger.
private struct SteadyHeight: ViewModifier {
    let exercise: Int
    @State private var height: CGFloat = 0
    @State private var tallest: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self, of: \.size.height) {
                height = $0
                tallest = max(tallest, $0)
            }
            .onChange(of: exercise) { tallest = height }
            // With very large text the panel is a part of the page, and the room would be a hole in it.
            .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 0 : tallest, alignment: .bottom)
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
