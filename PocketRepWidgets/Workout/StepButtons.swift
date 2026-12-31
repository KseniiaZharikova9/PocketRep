import AppIntents
import SwiftUI

/// The same buttons as in the app. During a pause there is only one.
struct StepButtons: View {
    let content: WorkoutActivityStatus
    let height: CGFloat

    var body: some View {
        HStack(spacing: Spacing.small) {
            if !content.isPaused {
                ForEach(content.step.answers, id: \.self) { button($0, isMain: true) { words($0) } }
                if let main = content.step.mainButton { button(main, isMain: true) { words($0) } }
                ForEach(content.step.otherButtons, id: \.self) { other in button(other, isMain: false) { label(other, $0) } }
            }
            if let pause = content.state.pauseButton {
                button(pause, isMain: content.isPaused) { title in
                    if content.isPaused { Label(title, systemImage: Icon.play) } else { icon(Icon.pause, title) }
                }
            }
        }
    }

    private func button(
        _ button: WorkoutActivityAttributes.Button, isMain: Bool, @ViewBuilder label: (String) -> some View
    ) -> some View {
        Button(intent: WorkoutCommandIntent(button.command, stepID: content.step.id)) { label(button.title) }
            .buttonStyle(ActivityButtonStyle(isMain: isMain, height: height))
    }

    /// Short words stay words. The others would not fit beside the main button.
    @ViewBuilder private func label(_ button: WorkoutActivityAttributes.Button, _ title: String) -> some View {
        switch button.command {
        case .nextExercise, .skipWalk: icon(Icon.forward, title)
        default: words(title)
        }
    }

    private func words(_ title: String) -> some View {
        FittingText(title, font: Typography.sectionTitle, smallerFont: Typography.caption.weight(.semibold))
    }

    private func icon(_ name: String, _ title: String) -> some View { Image(systemName: name).accessibilityLabel(Text(title)) }
}

private struct ActivityButtonStyle: ButtonStyle {
    let isMain: Bool
    let height: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.sectionTitle)
            .padding(.horizontal, Spacing.small)
            .frame(maxWidth: isMain ? .infinity : nil, minHeight: height)
            .frame(minWidth: ActivityLayout.smallestButtonWidth)
            .foregroundStyle(isMain ? Palette.onAccent : .white)
            .background(isMain ? Color.white : Palette.control, in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? Opacity.pressed : 1)
    }
}
