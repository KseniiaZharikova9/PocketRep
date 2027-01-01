import SwiftUI

/// A title, a large value, and buttons to lower or raise it. A tap on the value opens the keyboard for a bigger change.
struct StepperField: View {
    let title: LocalizedStringResource
    let value: String
    let isColumn: Bool
    var isEmpty = false
    let typing: Typing
    let onChange: (_ up: Bool) -> Void
    @State private var isTyping = false
    @State private var typed = ""

    /// Where a typed number goes.
    struct Typing {
        let isWhole: Bool
        let onEnter: (Double) -> Void

        static func decimal(_ onEnter: @escaping (Double) -> Void) -> Typing { Typing(isWhole: false, onEnter: onEnter) }

        static func whole(_ onEnter: @escaping (Int) -> Void) -> Typing {
            Typing(isWhole: true) { if let number = Int(exactly: $0.rounded()) { onEnter(number) } }
        }

        /// The keyboard has the decimal sign of the phone, which can differ from the one of the app.
        static func number(in text: String) -> Double? {
            Double(text.trimmingCharacters(in: .whitespaces).replacing(",", with: ".")).flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        }
    }

    var body: some View {
        let layout =
            isColumn
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.small)) : AnyLayout(HStackLayout(spacing: Spacing.small))
        layout {
            VStack(alignment: .leading) {
                Button(action: startTyping) {
                    Text(value).font(Typography.mainValue).lineLimit(1).contentTransition(.numericText())
                        .underline(pattern: .dot)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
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
        .accessibilityAction { startTyping() }
        .accessibilityValue(isEmpty ? Text(.workoutWeightNotEntered) : Text(verbatim: value))
        .alert(Text(title), isPresented: $isTyping) {
            TextField(text: $typed, prompt: Text(verbatim: value)) { Text(title) }
                .keyboardType(typing.isWhole ? .numberPad : .decimalPad)
                .elementID(.numberEntry)
            Button(.numberSave) { if let number = Typing.number(in: typed) { typing.onEnter(number) } }.elementID(.saveNumber)
            Button(.numberCancel, role: .cancel) {}
        }
    }

    /// The old number is the hint in an empty field, so nothing has to be deleted first.
    private func startTyping() {
        typed = ""
        isTyping = true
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
