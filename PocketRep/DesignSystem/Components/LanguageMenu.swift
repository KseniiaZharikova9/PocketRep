import SwiftUI

/// Switches the whole app at once.
struct LanguageMenu: View {
    @Bindable var settings: LanguageService

    var body: some View {
        Menu {
            Picker(
                .languageTitle,
                selection: Binding {
                    settings.current
                } set: {
                    settings.select($0)
                }
            ) {
                ForEach(AppLanguage.allCases, id: \.self) { Text($0.title) }
            }
            .pickerStyle(.inline)
        } label: {
            Label(.languageTitle, systemImage: Icon.language)
        }
        .elementID(.languageMenu)
    }
}
