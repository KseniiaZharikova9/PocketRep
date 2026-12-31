import Foundation

/// A pause stops every clock of the workout. Clocks are moments, so going on moves them by the length of the pause.
extension WorkoutDraft {
    /// The start of the workout as if there had been no pauses.
    var clockStart: Date { startedAt.addingTimeInterval(pausedSeconds ?? 0) }

    mutating func pause(at date: Date) {
        guard pausedAt == nil else { return }
        pausedAt = date
    }

    mutating func resume(at date: Date) {
        guard let pausedAt else { return }
        let length = max(date.timeIntervalSince(pausedAt), 0)
        self.pausedAt = nil
        pausedSeconds = (pausedSeconds ?? 0) + length
        restEndsAt = restEndsAt.map { $0 > pausedAt ? $0.addingTimeInterval(length) : $0 }
        changeOpenWalk { $0.startedAt = $0.startedAt?.addingTimeInterval(length) }
    }
}
