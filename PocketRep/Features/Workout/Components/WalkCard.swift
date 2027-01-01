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
                Text.countdown(start...end, pausedAt: pausedAt)
                    .font(Typography.hero.monospacedDigit())
                    .accessibilityLabel(Text(.walkTimeLeft))
                    .elementID(.walkTimer)
            } else {
                Button(.walkStart, systemImage: Icon.play, action: onStart).focusCardActionStyle().elementID(.startWalk)
            }
            // One main button at a time: first the start, then the end.
            if state.startedAt != nil {
                Button {
                    onEnd(.done)
                } label: {
                    Label(.walkDone, systemImage: Icon.selected)
                }
                .focusCardActionStyle().elementID(.walkDone)
            }
            FlowLayout(spacing: Spacing.small) {
                if state.startedAt == nil { Button(.walkDone) { onEnd(.done) }.focusCardSmallActionStyle().elementID(.walkDone) }
                Button(.walkSkip) { onEnd(.skipped) }.focusCardSmallActionStyle().elementID(.skipWalk)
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
