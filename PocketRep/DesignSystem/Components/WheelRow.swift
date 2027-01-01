import SwiftUI

/// A row that shows a value and opens a wheel to change it.
struct WheelRow<Value: Hashable>: View {
    let title: LocalizedStringResource
    let values: [Value]
    @Binding var selection: Value
    /// False while the value is only where the wheel starts.
    var isChosen = true
    /// Called when the wheel closes.
    var onChosen: () -> Void = {}
    let format: (Value) -> String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isPicking = false

    var body: some View {
        Button {
            isPicking = true
        } label: {
            let layout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                Text(title).foregroundStyle(Color.accentColor).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: Spacing.small) {
                    if isChosen {
                        Text(format(selection)).font(Typography.value).foregroundStyle(Color.accentColor)
                    } else {
                        Text(.onboardingChoose).font(Typography.rowTitle).captionColor()
                    }
                    Image(systemName: Icon.opensPicker).font(Typography.caption).guideColor()
                }
            }
            .frame(minHeight: TouchTarget.minimum)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isChosen ? Text(format(selection)) : Text(.onboardingChoose))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { isPicking = true }
        .sheet(isPresented: $isPicking, onDismiss: onChosen) {
            WheelSheet(title: title, values: values, selection: $selection, format: format)
        }
    }
}

struct WheelSheet<Value: Hashable>: View {
    let title: LocalizedStringResource
    let values: [Value]
    @Binding var selection: Value
    let format: (Value) -> String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Picker(title, selection: $selection) {
                ForEach(values, id: \.self) { Text(format($0)) }
            }
            .pickerStyle(.wheel)
            .screenTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(.pickerDone, role: .confirm) { dismiss() }.elementID(.pickerDone)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(Palette.card)
    }
}
