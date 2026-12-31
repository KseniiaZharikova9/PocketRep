/// How a workout differs from the plan, and why. Saved with the workout.
/// Several reasons can hold at once. They never add up: for each exercise the easiest one counts.
struct LoadReduction: Codable, Hashable, Sendable {
    enum Reason: String, Codable, CaseIterable, Sendable {
        case lighterWeek, weekOff, forgotToLog, twoWeeksOff, fourWeeksOff, eightWeeksOff, halfYearOff
        case mildCold, afterIllness, tired, sore, shorter, heavier, lighter, skipped
    }

    let reason: Reason
    var loadShare = 1.0
    /// Only below one in workouts from earlier versions, which had fewer sets.
    var setShare = 1.0
    /// Only in workouts from earlier versions.
    var maxSets: Int?
    /// Every set a step lighter. Nil in workouts from earlier versions.
    var isEasierWorkout: Bool?
    /// The first workout after a longer break trains everything once.
    var isFullBody = false
    /// Only this part of the body is spared.
    var area: BodyArea?
    var maxMinutes: Int?
    /// Only this exercise is meant.
    var exercise: Exercise.ID?
    /// Only in workouts from earlier versions.
    var oneSetLess: Set<Exercise.ID>?
    /// When it was said, compared with the others.
    var orderGiven: Int?
    /// The other reasons of the same workout. Nil in older workouts.
    var otherReasons: [LoadReduction]?

    /// The main reason first.
    var parts: [LoadReduction] {
        var main = self
        main.otherReasons = nil
        return [main] + (otherReasons ?? [])
    }

    var partsInOrder: [LoadReduction] { parts.sorted { ($0.orderGiven ?? 0) < ($1.orderGiven ?? 0) } }

    /// The strongest reason leads. Coming back after a break is always the strongest.
    static func combined(_ parts: [LoadReduction]) -> LoadReduction? {
        // Asked for more, but there is a reason to take it easy: that reason wins.
        let parts = parts.contains(where: \.asksForLess) ? parts.filter { $0.reason != .heavier } : parts
        /// The lowest one leads: a return after a break, then any easier workout, then the smallest share of the weight.
        func rank(_ part: LoadReduction) -> Double {
            if part.isReturn { return -1 }
            return part.isEasierWorkout == true ? part.loadShare / 2 : part.loadShare
        }
        guard let first = parts.indices.min(by: { rank(parts[$0]) < rank(parts[$1]) }) else { return nil }
        let placed = parts.enumerated().map { offset, part in
            var part = part
            part.orderGiven = part.orderGiven ?? offset
            return part
        }
        var loadReduction = placed[first]
        let others = placed.indices.filter { $0 != first }.map { placed[$0] }
        loadReduction.otherReasons = others.isEmpty ? nil : others
        return loadReduction
    }

    /// The body is starting again, so old weights do not count.
    var isRestart: Bool { reason == .halfYearOff }
    /// Such a workout says nothing about progress.
    var isEasy: Bool { !isRestart && parts.contains { $0.loadShare < 1 || $0.setShare < 1 || $0.isEasierWorkout == true } }
    /// Time and left out exercises say nothing about weight.
    var changesTargets: Bool { reason != .shorter && reason != .skipped }
    var asksForLess: Bool {
        switch reason {
        case .shorter, .skipped, .heavier: false
        case .lighterWeek, .weekOff, .forgotToLog, .twoWeeksOff, .fourWeeksOff, .eightWeeksOff, .halfYearOff,
            .mildCold, .afterIllness, .tired, .sore, .lighter:
            true
        }
    }
    /// Coming back after two weeks or more.
    var isReturn: Bool {
        switch reason {
        case .twoWeeksOff, .fourWeeksOff, .eightWeeksOff, .halfYearOff: true
        case .lighterWeek, .weekOff, .forgotToLog, .mildCold, .afterIllness, .tired, .sore, .shorter, .heavier, .lighter, .skipped: false
        }
    }

    private enum CodingKeys: String, CodingKey {
        case reason, loadShare, setShare, maxSets, isFullBody, area, maxMinutes, exercise, oneSetLess
        case isEasierWorkout = "isEasierSession"
        case orderGiven = "place"
        case otherReasons = "also"
    }
}
