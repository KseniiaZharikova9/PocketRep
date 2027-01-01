import SwiftUI

extension View {
    /// The title of a screen in the language of the app. Used instead of `navigationTitle`.
    func screenTitle(_ title: LocalizedStringResource?) -> some View { modifier(ScreenTitle(title: title)) }

    /// For a screen without a title. Otherwise the system names the button back to it, in the language of the iPhone.
    func backButtonTitle(_ title: LocalizedStringResource) -> some View { modifier(BackButtonText(title: title)) }
}

/// A navigation bar compares only the text it is given, not the language around it, so a title with the same key stays as it was.
/// Resolved here, the title changes together with the language.
private struct ScreenTitle: ViewModifier {
    let title: LocalizedStringResource?
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        content
            .navigationTitle(Text(verbatim: title?.string(in: locale) ?? ""))
            .modifier(BackButtonText(title: title))
    }
}

private struct BackButtonText: ViewModifier {
    let title: LocalizedStringResource?
    @Environment(LanguageService.self) private var language: LanguageService?

    func body(content: Content) -> some View {
        content.background { if let title, let language { BackButtonTitle(title: title, language: language) } }
    }
}

/// SwiftUI does not update a screen that is covered by another one, but the back button above it still reads its title.
private struct BackButtonTitle: UIViewControllerRepresentable {
    let title: LocalizedStringResource
    let language: LanguageService

    func makeUIViewController(context: Context) -> Controller { Controller(title: title, language: language) }
    func updateUIViewController(_ controller: Controller, context: Context) { controller.show(title) }

    final class Controller: UIViewController {
        private var resource: LocalizedStringResource
        private let language: LanguageService

        init(title: LocalizedStringResource, language: LanguageService) {
            resource = title
            self.language = language
            super.init(nibName: nil, bundle: nil)
            view.isUserInteractionEnabled = false
            follow()
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        func show(_ title: LocalizedStringResource) {
            resource = title
            apply()
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        private func follow() {
            withObservationTracking {
                _ = language.current
            } onChange: { [weak self] in
                Task { @MainActor in
                    self?.apply()
                    self?.follow()
                }
            }
        }

        private func apply() { screen?.navigationItem.backButtonTitle = resource.string(in: language.locale) }

        /// The controller the navigation bar takes its title from.
        private var screen: UIViewController? {
            var controller = parent
            while let current = controller, !(current.parent is UINavigationController) { controller = current.parent }
            return controller
        }
    }
}
