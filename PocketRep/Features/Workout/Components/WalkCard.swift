import SwiftUI

/// The walk to do now: how long, how fast, and a timer that can be left alone.
struct WalkCard: View {
    let state: WalkState
    let pausedAt: Date?
    let onStart: () -> Void
    let onEnd: (WalkState.Outcome) -> Void
    @State private var isOver = false
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(state.place.title).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
                Text(.walkOnTreadmill).font(Typography.rowDetail).captionColor()
                Text(state.place.advice).font(Typography.rowDetail).captionColor()
            }
            ValuePair {
                ValueWithCaption(value: Units.minutes(state.walk.minutes, locale: locale), caption: .walkTime, font: Typography.mainValue)
            } second: {
                ValueWithCaption(value: Units.speed(state.walk.speedKmh, locale: locale), caption: .walkSpeed, font: Typography.mainValue)
            }
            if let start = state.startedAt, let end = state.endsAt {
                Text(timerInterval: start...end, pauseTime: pausedAt, countsDown: true)
                    .font(Typography.hero.monospacedDigit())
                    .accessibilityLabel(Text(.walkTimeLeft))
                    .elementID(.walkTimer)
            } else {
                Button(.walkStart, systemImage: Icon.play, action: onStart).focusCardActionStyle().elementID(.startWalk)
            }
            VStack(spacing: Spacing.small) {
                Button {
                    onEnd(.done)
                } label: {
                    Label(.walkDone, systemImage: Icon.selected)
                }.focusCardActionStyle().elementID(.walkDone)
                Button(.walkSkip) { onEnd(.skipped) }.focusCardActionStyle().elementID(.skipWalk)
            }
        }
        .card(.focus)
        .task(id: [state.endsAt, pausedAt]) {
            guard pausedAt == nil, let end = state.endsAt, end > .now else { return }
            do {
                try await Task.sleep(for: .seconds(end.timeIntervalSinceNow))
                isOver = true
            } catch {
                // Done or skipped before the time was over.
            }
        }
        .sensoryFeedback(.success, trigger: isOver)
    }
}
