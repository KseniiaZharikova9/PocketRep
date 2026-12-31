import SwiftUI

/// Counts to a fixed moment, so it stays right when the app was in the background.
struct RestTimerView: View {
    let end: Date
    let onExtend: () -> Void
    let onEnd: () -> Void
    @State private var start = Date.now
    @State private var ended = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.medium)) : AnyLayout(HStackLayout(spacing: Spacing.small))
        layout {
            VStack(alignment: .leading) {
                Text(.workoutRest).font(Typography.caption).captionColor()
                Text(timerInterval: start...max(start, end), countsDown: true).font(Typography.value)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                Button(.workoutExtendRest(seconds: WorkoutConstants.restExtensionInSeconds), action: onExtend)
                Button(.workoutSkipRest, action: onEnd)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .padding(.leading, Spacing.card)
        .padding(.trailing, Spacing.small)
        .padding(.vertical, Spacing.small)
        .background(Palette.control, in: .rect(cornerRadius: CornerRadius.card))
        .task(id: end) {
            start = .now
            do {
                try await Task.sleep(for: .seconds(max(end.timeIntervalSinceNow, 0)))
                ended = true
                onEnd()
            } catch {
                // Skipped, or replaced by the next rest.
            }
        }
        .sensoryFeedback(.success, trigger: ended)
    }
}
