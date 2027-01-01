import Foundation

/// A change the user has not been told about yet.
enum PlanNotice: String, Codable, Sendable { case gymPlan }

struct TrainingPlan: Codable, Hashable, Sendable {
    var profile: UserProfile
    var schedule: WeekSchedule
    /// Counts up for as long as the app is used, also when the goal changes.
    var block: Int
    var emptyBarAnswers: [Exercise.ID: EmptyBarAnswer]
    var machines: [Exercise.ID: MachineSettings] = [:]
    var notice: PlanNotice?
    /// The block whose lighter week the user does as a normal one.
    var skippedLighterBlock: Int?
    /// Breaks in which the user trained without logging. Each is named by the workout before it.
    var unloggedBreaks: Set<WorkoutLog.ID> = []
    var answeredBreak: AnsweredBreak?
    var seenTips: Set<Tip> = []
    /// Counts finished blocks, starting with 1. Changing the plan does not count, so beginners do not get more sets early.
    var stage = 1
    var wishes = PlanWishes()
    /// Which rules the sets of the plan follow. Nil from before every set had its own weight.
    var setRules: Int?
    /// Small changes for the next workout or two.
    var adjustments: [NextWorkoutAdjustment] = []
    var blockAnswers = BlockAnswers()
    /// Newest first.
    var changes: [PlanChangeEntry] = []
    /// Places of older workouts the user deleted. They count as done, so the plan does not go back to them.
    var deletedWorkouts: Set<WorkoutPosition> = []

    var state: PlanState {
        PlanState(
            profile: profile, schedule: schedule, block: block, wishes: wishes, adjustments: adjustments, blockAnswers: blockAnswers,
            emptyBarAnswers: emptyBarAnswers)
    }

    var confirmedBars: Set<Exercise.ID> { Set(emptyBarAnswers.filter { $0.value == .yes }.keys) }
    /// Everything the user said is possible for them.
    var confirmed: Set<Exercise.ID> { confirmedBars.union(wishes.careful ?? []) }

    init(profile: UserProfile, schedule: WeekSchedule, block: Int = 1, emptyBarAnswers: [Exercise.ID: EmptyBarAnswer] = [:]) {
        self.profile = profile
        self.schedule = schedule
        self.block = block
        self.emptyBarAnswers = emptyBarAnswers
        setRules = PlanConstants.currentVersionOfSetRules
    }

    /// Plans from before blocks existed are in their first one.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        profile = try values.decode(UserProfile.self, forKey: .profile)
        schedule = try values.decode(WeekSchedule.self, forKey: .schedule)
        block = try values.decodeIfPresent(Int.self, forKey: .block) ?? 1
        emptyBarAnswers = try values.decodeIfPresent([Exercise.ID: EmptyBarAnswer].self, forKey: .emptyBarAnswers) ?? [:]
        machines = try values.decodeIfPresent([Exercise.ID: MachineSettings].self, forKey: .machines) ?? [:]
        notice = try values.decodeIfPresent(PlanNotice.self, forKey: .notice)
        skippedLighterBlock = try values.decodeIfPresent(Int.self, forKey: .skippedLighterBlock)
        unloggedBreaks = try values.decodeIfPresent(Set<WorkoutLog.ID>.self, forKey: .unloggedBreaks) ?? []
        answeredBreak = try values.decodeIfPresent(AnsweredBreak.self, forKey: .answeredBreak)
        seenTips = try values.decodeIfPresent(Set<Tip>.self, forKey: .seenTips) ?? []
        stage = try values.decodeIfPresent(Int.self, forKey: .stage) ?? block
        wishes = try values.decodeIfPresent(PlanWishes.self, forKey: .wishes) ?? PlanWishes()
        setRules = try values.decodeIfPresent(Int.self, forKey: .setRules)
        adjustments = try values.decodeIfPresent([NextWorkoutAdjustment].self, forKey: .adjustments) ?? []
        blockAnswers = try values.decodeIfPresent(BlockAnswers.self, forKey: .blockAnswers) ?? BlockAnswers()
        changes = try values.decodeIfPresent([PlanChangeEntry].self, forKey: .changes) ?? []
        deletedWorkouts = try values.decodeIfPresent(Set<WorkoutPosition>.self, forKey: .deletedWorkouts) ?? []
    }

    /// The age today, without asking again.
    func age(history: [WorkoutLog], now: Date) -> Int { profile.age(on: now, countedFrom: history.last?.finishedAt ?? now) }

    /// Nil before the first workout, when it was just entered.
    func daysSinceBodyWeight(history: [WorkoutLog], now: Date, dayCounter: any DayCounting) -> Int? {
        (profile.weightCheckedAt ?? history.last?.finishedAt).map { dayCounter.days(from: $0, to: now) }
    }

    func machine(for id: Exercise.ID) -> MachineSettings { machines[id] ?? MachineSettings() }

    private enum CodingKeys: String, CodingKey {
        case profile, block, machines, notice, skippedLighterBlock, seenTips, stage, wishes, setRules, adjustments, changes, blockAnswers
        case deletedWorkouts
        case schedule = "plan"
        case emptyBarAnswers = "barAnswers"
        case unloggedBreaks = "filledGaps"
        case answeredBreak = "askedGap"
    }
}
