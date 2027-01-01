import SwiftUI

/// The body weight on a wheel, in the unit of the user. Saved in kilograms.
struct WeightRow: View {
    let title: LocalizedStringResource
    @Binding var kilograms: Double
    var isChosen = true
    var onChosen: () -> Void = {}
    @Environment(\.locale) private var locale

    var body: some View {
        WheelRow(
            title: title, values: UserProfile.weightChoices(in: locale.weightUnit), selection: $kilograms.onWheel(in: locale.weightUnit),
            isChosen: isChosen, onChosen: onChosen
        ) { Units.weight($0, locale: locale) }
    }
}

extension Binding where Value == Double {
    /// A weight from the other unit is between two choices. The wheel stands on the nearest one, and nothing changes until it turns.
    func onWheel(in unit: WeightUnit) -> Binding<Double> {
        Binding {
            unit.inKilograms(unit.value(ofKilograms: wrappedValue).rounded())
        } set: {
            wrappedValue = $0
        }
    }
}
