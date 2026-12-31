/// The numbers of the sourced rules, checked once when the app starts.
struct TrainingRuleValues: Sendable {
    var ageFromWhichBreaksCountAsLonger = 65

    var weeksInWhichBeginnersLearnTheMovements = 12

    var repsInReserveOfOpeningExercise = 4
    var repsInReserveAfterBreak = 4
    var heavyFirst: Set<Exercise.ID> = []
    var breaks: [BreakStage] = []
    var hoursUntilMusclesAreRested = 48.0
    /// The shortest rest the sources support, in seconds.
    var shortestRestInSeconds = (standard: 60, heavy: 120)
    /// Of the normal weight and sets.
    var shareOfWeightWithCold = 0.8
    var shareOfWeightAfterIllness = 0.8

    /// Used when the file cannot be read: the lightest start, and no help after breaks.
    static let careful = TrainingRuleValues()

    private init() {}

    func leastRest(from seconds: Int) -> Int {
        min(seconds, seconds >= shortestRestInSeconds.heavy ? shortestRestInSeconds.heavy : shortestRestInSeconds.standard)
    }

    init(_ book: TrainingRuleBook) throws {
        ageFromWhichBreaksCountAsLonger = try book.count("minAge", of: .olderBeginnerLoad)
        weeksInWhichBeginnersLearnTheMovements = try book.count("weeks", of: .beginnerVolume)
        repsInReserveOfOpeningExercise = try book.count("minReserve", of: .abductionBeforeBridge)
        repsInReserveAfterBreak = try book.count("maxReserve", of: .easyReturn)
        heavyFirst = Set(book[.heavyFirst]?.exercises ?? [])
        shortestRestInSeconds = (try book.count("minSeconds", of: .rest), try book.count("minSeconds", of: .restHeavy))
        hoursUntilMusclesAreRested = try book.value("minHours", of: .recovery)
        shareOfWeightWithCold = min(try book.value("loadFactor", of: .mildCold), 1)
        shareOfWeightAfterIllness = min(try book.value("loadFactor", of: .afterIllness), 1)
        breaks = [
            try BreakStage(.weekOff, .none, in: book),
            try BreakStage(.twoWeeksOff, .workouts(try book.count("lighterSessions", of: .twoWeeksOff)), in: book),
            try BreakStage(.fourWeeksOff, .weeks(try book.count("lighterWeeks", of: .fourWeeksOff)), in: book),
            try BreakStage(
                .eightWeeksOff,
                .partOfBreak(
                    try book.value("weeksPerGapWeek", of: .eightWeeksOff),
                    weeks: try book.count("minWeeks", of: .eightWeeksOff)...(try book.count("maxWeeks", of: .eightWeeksOff))), in: book),
            try BreakStage(.halfYearOff, .weeks(try book.count("lighterWeeks", of: .halfYearOff)), in: book),
        ]
    }
}
