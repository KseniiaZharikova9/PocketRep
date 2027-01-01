/// Names of the elements the tap tests look for. One file for the app and the tests. VoiceOver never reads them.
struct ElementID: Hashable, Sendable {
    let name: String

    private init(_ parts: Any...) { name = parts.map { "\($0)" }.joined(separator: ".") }
}

// MARK: Language

extension ElementID {
    static let languageMenu = ElementID("language", "menu")
}

// MARK: Settings

extension ElementID {
    static let settings = ElementID("settings", "open")
    static let closeSettings = ElementID("settings", "close")
    static let yourData = ElementID("settings", "yourData")
    static let trainingDays = ElementID("settings", "trainingDays")
    static let reminderSwitch = ElementID("settings", "reminder")
    static func languageChoice(_ language: String) -> ElementID { ElementID("settings", "language", language) }
    static func unitChoice(_ unit: String) -> ElementID { ElementID("settings", "unit", unit) }
    static func weekday(_ number: Int) -> ElementID { ElementID("settings", "weekday", number) }
}

// MARK: Barbell

extension ElementID {
    static func barbellScene(at place: String) -> ElementID { ElementID("barbell", "scene", place) }
    static func barbellPicture(at place: String) -> ElementID { ElementID("barbell", "picture", place) }
}

// MARK: New block

extension ElementID {
    /// On the card of the finished block.
    static let finishedBlockNext = ElementID("block", "next")
    static let startBlock = ElementID("block", "start")
    static let skipOffers = ElementID("block", "skip")
    static let sameBodyWeight = ElementID("bodyWeight", "same")
    static let updateBodyWeight = ElementID("bodyWeight", "update")
    static let undoChange = ElementID("change", "undo")

    static func levelAnswer(accepts: Bool) -> ElementID { ElementID("block", "level", accepts) }
    static func offerAnswer(_ exercise: String, accepts: Bool) -> ElementID { ElementID("block", "offer", exercise, accepts) }
}

// MARK: Today

extension ElementID {
    /// On the card of the next workout.
    static let todayExercises = ElementID("today", "exercises")
}

// MARK: Break

extension ElementID {
    static let didNotTrain = ElementID("break", "didNotTrain")
    static let forgotToLog = ElementID("break", "forgotToLog")
}

// MARK: Plan and history

extension ElementID {
    static let allWeeks = ElementID("plan", "allWeeks")
    static let sources = ElementID("plan", "sources")
    static let privacy = ElementID("plan", "privacy")
    static let licences = ElementID("plan", "licences")
    static let sentryLicence = ElementID("licences", "sentry")
    static let bringBack = ElementID("plan", "bringBack")
    static let startOver = ElementID("plan", "startOver")
    static let confirmStartOver = ElementID("plan", "confirmStartOver")

    static let finishedWorkout = ElementID("history", "session")
    static let previousMonth = ElementID("history", "previousMonth")
    static let exerciseHistory = ElementID("history", "exercise")
    static let editWorkout = ElementID("history", "edit")

    static func workout(week: Int, day: Int) -> ElementID { ElementID("session", week, day) }
    static func splitChoice(_ split: String) -> ElementID { ElementID("settings", "split", split) }
}

// MARK: Diagnostics

extension ElementID {
    static let allowDiagnostics = ElementID("diagnostics", "allow")
    static let declineDiagnostics = ElementID("diagnostics", "decline")
    static let diagnosticsSwitch = ElementID("diagnostics", "switch")
}

// MARK: Onboarding

extension ElementID {
    static let begin = ElementID("onboarding", "begin")
    static let nextStep = ElementID("onboarding", "next")
    static let createPlan = ElementID("onboarding", "create")
    static let toFirstWorkout = ElementID("onboarding", "toFirstWorkout")
    static let ageRow = ElementID("onboarding", "age")
    static let heightRow = ElementID("onboarding", "height")
    static let weightRow = ElementID("onboarding", "weight")
    static let pickerDone = ElementID("picker", "done")
    static func sexChoice(_ sex: String) -> ElementID { ElementID("onboarding", "sex", sex) }
    static func goalChoice(_ goal: String) -> ElementID { ElementID("onboarding", "goal", goal) }
    static func experienceChoice(_ experience: Int) -> ElementID { ElementID("onboarding", "experience", experience) }
}

// MARK: Adjust

extension ElementID {
    static let adjust = ElementID("adjust", "open")
    static let applyChange = ElementID("adjust", "apply")
    static let cancelChange = ElementID("adjust", "cancel")
    static let closeAnswer = ElementID("adjust", "closeAnswer")
    static let oneExerciseHurts = ElementID("adjust", "oneExerciseHurts")
    static let tooEasy = ElementID("adjust", "tooEasy")
    static let tooHard = ElementID("adjust", "tooHard")
    static let tired = ElementID("adjust", "tired")
    static let stillIll = ElementID("adjust", "stillIll")
    static let recovered = ElementID("adjust", "recovered")
    static let leaveOut = ElementID("adjust", "leaveOut")
    static let makeEasier = ElementID("adjust", "makeEasier")

    static func adjustTopic(_ topic: AdjustTopic) -> ElementID { ElementID("adjust", "topic", topic) }
    static func timeLimit(minutes: Int) -> ElementID { ElementID("adjust", "minutes", minutes) }
    static func soreArea(_ area: String) -> ElementID { ElementID("adjust", "sore", area) }
    static func hurtingArea(_ area: String) -> ElementID { ElementID("adjust", "hurts", area) }
    static func moreWork(for muscle: String) -> ElementID { ElementID("adjust", "focus", muscle) }
    static func exerciseChoice(_ exercise: String) -> ElementID { ElementID("adjust", "exercise", exercise) }
}

// MARK: Workout

extension ElementID {
    static let startWorkout = ElementID("workout", "start")
    static let closeWorkout = ElementID("workout", "close")
    static let keepWorkout = ElementID("workout", "keep")
    static let resumeWorkout = ElementID("workout", "resume")
    static let pauseWorkout = ElementID("workout", "pause")
    static let setDone = ElementID("workout", "setDone")
    static func set(_ number: Int) -> ElementID { ElementID("workout", "set", number) }
    static func mark(_ number: Int) -> ElementID { ElementID("workout", "mark", number) }
    static let bringBackMark = ElementID("workout", "bringBackMark")
    static let weightField = ElementID("workout", "weight")
    static let repsField = ElementID("workout", "reps")
    static let numberEntry = ElementID("workout", "number")
    static let saveNumber = ElementID("workout", "saveNumber")
    static let workoutMenu = ElementID("workout", "menu")
    static let nextExercise = ElementID("workout", "next")
    static let skipRest = ElementID("rest", "skip")
    static let howItWorks = ElementID("plan", "howItWorks")
    static let summaryDetails = ElementID("summary", "details")
    static let finishWorkout = ElementID("workout", "finish")
    static let confirmFinishEarly = ElementID("workout", "confirmFinishEarly")
    static let closeSummary = ElementID("workout", "closeSummary")

    static let openSwap = ElementID("swap", "open")
    static func swapScope(staysInPlan: Bool) -> ElementID { ElementID("swap", "scope", staysInPlan) }
    static let closeSwap = ElementID("swap", "close")
    static let confirmSwap = ElementID("swap", "yes")
    static let declineSwap = ElementID("swap", "no")

    static let startWalk = ElementID("walk", "start")
    static let walkTimer = ElementID("walk", "timer")
    static let walkDone = ElementID("walk", "done")
    static let skipWalk = ElementID("walk", "skip")

    static func walkLine(_ place: String) -> ElementID { ElementID("walk", "line", place) }
    static func swapChoice(_ exercise: String) -> ElementID { ElementID("swap", "exercise", exercise) }
    static func repsInReserve(_ answer: Int) -> ElementID { ElementID("spareReps", "\(answer)") }
    static func firstSetAnswer(_ answer: String) -> ElementID { ElementID("repsLeft", answer) }
}
