import AppIntents
import Foundation

/// A button on the Lock Screen. The system runs it in the process of the app, without opening the app.
struct WorkoutCommandIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "activity.commandName"
    static let isDiscoverable = false

    /// A `WorkoutCommand` as JSON, because an intent carries only simple values.
    @Parameter(title: "activity.commandName") var command: String
    @Parameter(title: "activity.commandName") var stepID: String

    @Dependency private var receiver: WorkoutCommandReceiver

    init() {}

    init(_ command: WorkoutCommand, stepID: String) {
        // The cases hold only texts and numbers, so this cannot fail. An empty command would do nothing.
        self.command = (try? JSONEncoder().encode(command)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        self.stepID = stepID
    }

    func perform() async throws -> some IntentResult {
        await receiver.receive(try JSONDecoder().decode(WorkoutCommand.self, from: Data(command.utf8)), stepID)
        return .result()
    }
}

/// The app sets it at launch. In the widget it is never asked for.
struct WorkoutCommandReceiver: Sendable {
    let receive: @MainActor @Sendable (WorkoutCommand, _ stepID: String) async -> Void
}
