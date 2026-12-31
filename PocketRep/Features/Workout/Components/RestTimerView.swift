import SwiftUI

/// Counts to a fixed moment, so it stays right when the app was in the background.
struct RestTimerView: View {
    let end: Date
    let pausedAt: Date?
    let onExtend: () -> Void
    let onEnd: () -> Void
    @State private var start = Date.now
    @State private var ended = false

    var body: some View {
        // In one row while the words fit.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.small) {
                time
                buttons.fixedSize()
            }
            VStack(spacing: Spacing.small) {
                time
                HStack(spacing: Spacing.small) { buttons.buttonSizing(.flexible) }
            }
            VStack(spacing: Spacing.small) {
                time
                buttons.buttonSizing(.flexible)
            }
        }
        .padding(.leading, Spacing.card)
        .padding(.trailing, Spacing.small)
        .padding(.vertical, Spacing.small)
        .background(Palette.control, in: .rect(cornerRadius: CornerRadius.card))
        .task(id: [end, pausedAt]) {
            start = pausedAt ?? .now
            guard pausedAt == nil else { return }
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

    private var time: some View {
        VStack(alignment: .leading) {
            Text(.workoutRest).font(Typography.caption).captionColor()
            Text(timerInterval: start...max(start, end), pauseTime: pausedAt, countsDown: true).font(Typography.value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var buttons: some View {
        Group {
            Button(.workoutExtendRest(seconds: WorkoutConstants.restExtensionInSeconds), action: onExtend)
            Button(.workoutSkipRest, action: onEnd).elementID(.skipRest)
        }
        .lineLimit(1)
        .buttonStyle(.glass)
        .controlSize(.large)
    }
}
