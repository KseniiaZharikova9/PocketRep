import Foundation

/// Time on the treadmill, the only endurance work of the app.
struct Walk: Codable, Hashable, Sendable {
    var minutes: Int
    let speedKmh: Double
}

/// The walk before and after the exercises of one workout. Nil where there is none.
struct Walks: Codable, Hashable, Sendable {
    enum Place: String, Codable, CaseIterable, Sendable { case before, after }

    var before: Walk?
    var after: Walk?

    var minutes: Int { (before?.minutes ?? 0) + (after?.minutes ?? 0) }

    subscript(place: Place) -> Walk? {
        switch place {
        case .before: before
        case .after: after
        }
    }
}

/// What happened to a walk of a workout in progress.
struct WalkState: Codable, Hashable, Sendable {
    enum Outcome: String, Codable, Sendable { case done, skipped }

    let place: Walks.Place
    let walk: Walk
    var startedAt: Date?
    var endedAt: Date?
    var outcome: Outcome?

    /// A moment, not a countdown, so it stays right while the app is in the background.
    var endsAt: Date? { startedAt?.addingTimeInterval(TimeInterval(walk.minutes * TimeConstants.secondsPerMinute)) }
}

extension WalkState {
    static func all(of day: TrainingDay) -> [WalkState] {
        Walks.Place.allCases.compactMap { place in day.walks?[place].map { WalkState(place: place, walk: $0) } }
    }
}
