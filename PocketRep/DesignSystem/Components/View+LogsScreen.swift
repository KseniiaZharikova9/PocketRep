import SwiftUI

extension View {
    /// Notes in the log that this screen came to the front.
    func logsScreen(_ screen: AppScreen) -> some View { modifier(ScreenLog(screen: screen)) }
}

private struct ScreenLog: ViewModifier {
    let screen: AppScreen
    @Environment(\.appLogger) private var logger

    func body(content: Content) -> some View { content.onAppear { logger?.record(.screenShown(screen)) } }
}

extension EnvironmentValues {
    @Entry var appLogger: (any AppLogger)?
}
