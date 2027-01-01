import SwiftUI

/// What stays at the bottom edge: the rest, and the way on after the last set. Everything about a set is a part of the page.
struct WorkoutControls: View {
    let model: WorkoutViewModel
    let onFinish: () -> Void

    var body: some View {
        VStack(spacing: Spacing.medium) {
            VStack(spacing: 0) {
                if let end = model.restEndsAt {
                    RestTimerView(
                        end: end, pausedAt: model.pausedAt, onExtend: model.extendRest, onSkip: model.endRest, onEnd: model.restIsOver)
                }
            }
            .modifier(SteadyHeight(exercise: model.index))
            // The walk card asks first. A question can be left out, so the way on is there too.
            if model.walk == nil, !model.correctsDoneSet, model.current?.isDone == true {
                if model.nextIndex == nil {
                    Button(.workoutFinish, action: onFinish).primaryActionStyle().disabled(model.isSaving).elementID(.finishWorkout)
                } else {
                    Button(.workoutNext, action: model.goToNext).primaryActionStyle().elementID(.nextExercise)
                }
            }
        }
    }
}

/// Keeps the room of the rest until the next exercise. When it ends by itself, a page that is scrolled to its end would otherwise
/// move under the finger. The room is empty: the page is seen and tapped through it.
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
            // With very large text the rest is a part of the page, and the room would be a hole in it.
            .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 0 : tallest, alignment: .bottom)
    }
}
