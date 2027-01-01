import SwiftUI

/// Kilograms or pounds. The region of the iPhone decides until the user does.
struct UnitsQuestion: View {
    let language: LanguageService

    var body: some View {
        CardSection(title: .settingsUnits) {
            ChipGroup(
                options: WeightUnit.allCases, title: \.title, isSelected: { $0 == language.weightUnit },
                elementID: { .unitChoice($0.rawValue) }, onTap: language.select)
            Note(text: .settingsUnitsHelp)
        }
    }
}
