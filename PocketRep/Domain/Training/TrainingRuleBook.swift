import Foundation

/// The sourced rules this version uses. Reasons are in Rules.xcstrings under the same name.
enum RuleID: String, CaseIterable, Sendable {
    case compoundFirst = "order-compound-first"
    case heavyFirst = "order-heavy-demanding-first"
    case coreLast = "order-core-last"
    case abductionBeforeBridge = "order-abduction-bridge"
    case alternateMuscles = "order-alternate-muscles"
    case beginnerLoad = "start-load-share"
    case olderBeginnerLoad = "start-load-older"
    case noMaxTest = "start-load-no-max-test"
    case trialOnMachines = "start-load-bodyweight-guess"
    case machinesForBeginners = "start-machines-beginner"
    case assistance = "start-assisted-inverse"
    case repsInReserve = "start-reps-in-reserve"
    case smallSteps = "beginner-extra-margin"
    case repsTable = "percent-reps-table"
    case addWeight = "progress-2-for-2"
    case addReps = "progress-reps-instead"
    case lowerWeight = "progress-missed"
    case beginnerVolume = "beginner-volume-start"
    case twiceAWeek = "frequency-min"
    case rest = "rest-growth"
    case restHeavy = "rest-heavy"
    case warmUp = "warmup-specific"
    case walkBefore = "walk-before-training"
    case walkAfter = "walk-after-training"
    case lighterWeek = "deload-optional"
    case breathing = "safety-breathing"
    case pregnancy = "safety-pregnancy"
    case jointPain = "safety-joint-pain"
    case oneNewThing = "teach-gradually"
    case missedWorkouts = "break-under-week"
    case weekOff = "break-one-week"
    case twoWeeksOff = "break-two-weeks"
    case fourWeeksOff = "break-four-weeks"
    case eightWeeksOff = "break-eight-weeks"
    case halfYearOff = "break-half-year"
    case olderBreak = "break-older"
    case forgotToLog = "break-forgot-to-log"
    case easyReturn = "return-rebuild-cap"
    case recovery = "recovery-same-muscle"
    case recoveryLegs = "recovery-legs-longer"
    case otherMuscles = "recovery-alternate-days"
    case restWhenIll = "illness-do-not-train"
    case mildCold = "illness-mild-cold"
    case afterIllness = "illness-return"
    case limitedEdit = "chat-limited-edit"
    case splitEqual = "split-equal"
    case splitByDays = "split-by-days"
}

/// How well a rule is supported.
enum Evidence: String, Decodable, Sendable { case strong, moderate, limited, guideline, preference }

struct TrainingRule: Decodable, Sendable {
    let id: String
    let evidence: Evidence
    let sources: [URL]
    let values: [String: Double]?
    let exercises: [Exercise.ID]?
}

/// The rules as they are in TrainingRules.json. Rules this version does not use are ignored.
struct TrainingRuleBook: Decodable, Sendable {
    private struct Missing: Error { let name: String }
    private enum CodingKeys: String, CodingKey { case rules }

    private let rules: [RuleID: TrainingRule]

    init(from decoder: any Decoder) throws {
        let all = try decoder.container(keyedBy: CodingKeys.self).decode([TrainingRule].self, forKey: .rules)
        rules = Dictionary(all.compactMap { rule in RuleID(rawValue: rule.id).map { ($0, rule) } }) { first, _ in first }
        for id in RuleID.allCases where rules[id] == nil { throw Missing(name: id.rawValue) }
    }

    subscript(id: RuleID) -> TrainingRule? { rules[id] }

    func value(_ name: String, of id: RuleID) throws -> Double {
        guard let value = rules[id]?.values?[name], value >= 0 else { throw Missing(name: "\(id.rawValue).\(name)") }
        return value
    }

    private static let percentInOneWhole = 100.0

    func share(_ name: String, of id: RuleID) throws -> Double { try value(name, of: id) / Self.percentInOneWhole }
    func count(_ name: String, of id: RuleID) throws -> Int { Int(try value(name, of: id)) }
}
