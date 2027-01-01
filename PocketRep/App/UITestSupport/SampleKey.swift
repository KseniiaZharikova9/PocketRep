/// The environment of a start with a made-up user. One file for the app and the tap tests.
enum SampleKey: String {
    case days = "SAMPLE_DAYS"
    case finishedWorkouts = "SAMPLE_DONE"
    /// How long ago the last workout was. Without it there was no break.
    case daysSinceLastWorkout = "SAMPLE_DAYS_AWAY"
    /// How many repetitions were left after every middle set. Without it nobody answered.
    case repsInReserve = "SAMPLE_SPARE"
    case language = "SAMPLE_LANGUAGE"
    case story = "SAMPLE_STORY"
    /// The rest after every working set. Without it the plan decides.
    case restInSeconds = "SAMPLE_REST"
    /// Any value starts with the question about diagnostics. Nothing is sent.
    case asksAboutDiagnostics = "SAMPLE_ASKS_DIAGNOSTICS"
    /// Any value shows the live barbell and its still picture instead of the app.
    case comparesBarbells = "SAMPLE_BARBELLS"
}

/// How the training of the made-up user went.
enum SampleStory: String {
    case asPlanned
    /// The same weight and repetitions all the time.
    case standstill
    /// A beginner who lifts more every time, for months.
    case readyForNextLevel
    /// A beginner whose assisted pull-up needs no help any more.
    case withoutHelp
    /// As planned, but so slowly that the body weight is old.
    case halfYear
}
