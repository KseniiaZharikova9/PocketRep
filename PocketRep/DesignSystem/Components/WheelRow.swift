import SwiftUI

/// A row that shows a value and opens a wheel to change it.
struct WheelRow<Value: Hashable>: View {
    let title: LocalizedStringResource
    let values: [Value]
    @Binding var selection: Value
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
                    Text(format(selection)).font(Typography.value).foregroundStyle(Color.accentColor)
                    Image(systemName: Icon.opensPicker).font(Typography.caption).captionColor()
                }
            }
            .frame(minHeight: TouchTarget.minimum)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(format(selection)))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { isPicking = true }
        .sheet(isPresented: $isPicking) {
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
                    Button(.pickerDone, role: .confirm) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(Palette.card)
    }
}
