/// Saves the workout in progress in the order of the changes, without making the screen wait.
@MainActor
final class DraftSaver {
    private let repository: any WorkoutRecording
    private var pendingSave: Task<Void, Never>?

    init(repository: any WorkoutRecording) { self.repository = repository }

    func save(_ draft: WorkoutDraft, onFailure: @escaping @MainActor (any Error) -> Void) {
        let previous = pendingSave
        pendingSave = Task {
            await previous?.value
            do {
                try await repository.save(draft)
            } catch {
                onFailure(error)
            }
        }
    }

    func finish() async { await pendingSave?.value }
}
