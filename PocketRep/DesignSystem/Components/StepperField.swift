import SwiftUI

/// A title, a large value, and buttons to lower or raise it.
struct StepperField: View {
    let title: LocalizedStringResource
    let value: String
    let isColumn: Bool
    var isEmpty = false
    let onChange: (_ up: Bool) -> Void

    var body: some View {
        let layout =
            isColumn
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.small)) : AnyLayout(HStackLayout(spacing: Spacing.small))
        layout {
            VStack(alignment: .leading) {
                Text(value).font(Typography.mainValue).lineLimit(1).contentTransition(.numericText())
                Text(title).font(Typography.caption).captionColor()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: Spacing.small) {
                button(.workoutLess, Icon.less, up: false)
                button(.workoutMore, Icon.more, up: true)
            }
        }
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onChange(true)
            case .decrement: onChange(false)
            @unknown default: break
            }
        }
        .accessibilityValue(isEmpty ? Text(.workoutWeightNotEntered) : Text(verbatim: value))
    }

    private func button(_ label: LocalizedStringResource, _ symbol: String, up: Bool) -> some View {
        Button {
            onChange(up)
        } label: {
            Label(label, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(Typography.sectionTitle)
                .frame(width: TouchTarget.comfortable, height: TouchTarget.comfortable)
                .background(.foreground.opacity(Opacity.controlOnFocus), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
    }
}
