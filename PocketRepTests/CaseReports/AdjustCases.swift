import Foundation
import Testing
@testable import PocketRep

extension AdjustNote {
    static let samples: [AdjustNote] = [
        .restNow, .pain, .alreadyDone, .alreadyProtected, .noEffect, .notPossible, .noHeavier, .nothingToLower, .setDuringWorkout,
        .trainedLater(day: 2), .firstSetTells, .easyOnPurpose, .harderExercise, .fewerReps, .shorterRest, .thighsGetLess, .careful,
        .noOtherExercise, .focusTooEarly, .focusNotInWeek, .focusFull, .oneExerciseLeft,
    ]
}

/// What every answer in Adjust really does, for made-up users. It records, it does not judge.
/// The numbers of the cases never change, so a test can name one.
@MainActor
struct AdjustCases {
    /// Made once for all tests.
    static let all = Task { try await AdjustCases().made() }

    struct Profile: Encodable {
        let sex: String, age: Int, weightKg: Double, heightCm: Double, level: String, goal: String, daysPerWeek: Int, split: String,
            protected: [String]
        init(_ profile: UserProfile) {
            (sex, age, weightKg, heightCm) = (profile.sex.rawValue, profile.age, profile.weightKg, profile.heightCm)
            (level, goal, daysPerWeek, split) = ("\(profile.experience)", profile.goal.rawValue, profile.daysPerWeek, "\(profile.split)")
            protected = profile.limitations.map(\.rawValue).sorted()
        }
    }
    struct Done: Encodable { let exercise: String, sets: [SetLog] }
    struct Log: Encodable {
        let sessions: Int, block: Int, week: Int?, lastEffort: String?, lastResult: String?, repsLeftAfterMiddleSet: Int?,
            lastSession: [Done]
    }
    struct Item: Encodable, Equatable {
        let exercise: String, sets: Int, from: Int, to: Int, unit: String, restSeconds: Int, repsInReserve: Int, target: Int?,
            weightKg: Double?, weightReason: String?, mode: String?, rows: [Row]?
    }
    /// One set as the plan has it, the warm-up first.
    struct Row: Encodable, Equatable { let kind: String, count: Int, weightKg: Double? }
    struct ReportedWorkout: Encodable, Equatable { let day: Int, minutes: Int, sets: Int, reasons: [String], exercises: [Item] }
    struct Plan: Encodable, Equatable { let block: Int, daysPerWeek: Int, split: String, protected: [String], days: [ReportedWorkout] }
    struct Case: Encodable {
        let id: Int, option: String, tags: [String], profile: Profile, log: Log, appliedBefore: [String]
        let choice: String, outcome: String, reasonIDs: [String], reasons: [String]
        /// Without any time limit, to compare a shorter workout with.
        let sessionWithoutLimit: ReportedWorkout?
        let sessionBefore: ReportedWorkout?, sessionAfter: ReportedWorkout?, planBefore: Plan?, planAfter: Plan?
    }

    private enum Choice { case adjust(AdjustOption), days(Int), split(TrainingSplit) }
    private enum LastResult: String, CaseIterable { case asPlanned, fewerReps }

    /// One made-up user in one situation.
    private struct Scene {
        var profile = UserProfile()
        var sessions = 0
        var effort: Effort?
        var last = LastResult.asPlanned
        /// The optional question after the middle set. Those who did fewer repetitions leave it open.
        var spare: RepsInReserveAnswer? { last == .asPlanned ? .two : nil }
        var confirmsBar = false
        var first: [AdjustOption] = []
        var repeats = false
        var tags: [String] = []
    }

    private static let count = 20
    private static let platesUp = 6
    private let rules: TrainingRules
    private let workoutBuilder: NextWorkoutBuilder
    private let editor: TrainingPlanEditor

    init() async throws {
        rules = try .test()
        workoutBuilder = NextWorkoutBuilder(rules: rules, predictor: PersonalAbilityAdapter())
        editor = TrainingPlanEditor(rules: rules, ranking: try await ModelExerciseRanking.loaded())
    }

    private func made() async throws -> [Case] {
        let options: [(String, (Int, TrainingScenario, AdjustViewModel) -> Choice?)] =
            PlanConstants.timeLimitChoicesInMinutes.map { minutes in ("time-\(minutes)", { _, _, _ in .adjust(.shorter(minutes: minutes)) })
            }
            + BodyArea.allCases.map { area in ("sore-\(area.rawValue)", { _, _, _ in .adjust(.sore(area)) }) }
            + [
                ("tired", { _, _, _ in .adjust(.tired) }), ("still-ill", { _, _, _ in .adjust(.stillIll) }),
                ("better-now", { _, _, _ in .adjust(.recovered) }),
            ]
            + Limitation.allCases.map { area in ("hurts-\(area.rawValue)", { _, _, _ in .adjust(.hurts(area)) }) }
            + [
                ("too-easy", { _, _, _ in .adjust(.tooEasy) }), ("too-hard", { _, _, _ in .adjust(.tooHard) }),
                ("swap", { index, _, model in Self.swap(index, model, hurts: false) }),
                ("swap-because-it-hurts", { index, _, model in Self.swap(index, model, hurts: true) }),
                (
                    "focus",
                    { index, _, model in
                        model.focusChoices.isEmpty ? nil : .adjust(.focus(model.focusChoices[index % model.focusChoices.count]))
                    }
                ),
                (
                    "days",
                    { index, user, _ in
                        let others = UserProfile.daysChoices.filter { $0 != user.store.plan.profile.daysPerWeek }
                        return .days(others[index % others.count])
                    }
                ),
                (
                    "split",
                    { _, user, _ in
                        let profile = user.store.plan.profile
                        return TrainingSplit.choices(daysPerWeek: profile.daysPerWeek).first { $0 != profile.split }.map(Choice.split)
                    }
                ),
            ]
        var cases: [Case] = []
        for (name, choose) in options {
            for index in 0..<Self.count {
                if let item = try await make(cases.count + 1, name, scene(index, for: name), index, choose) { cases.append(item) }
            }
        }
        return cases
    }

    private static func swap(_ index: Int, _ model: AdjustViewModel, hurts: Bool) -> Choice? {
        guard !model.planned.isEmpty else { return nil }
        let old = model.planned[index * 3 % model.planned.count]
        guard let new = model.alternatives(to: old.id, hurts: hurts).first else { return .adjust(hurts ? .skip(old.id) : .lighten(old.id)) }
        return .adjust(.swap(old.id, with: new.id))
    }

    /// Twenty situations. The first ones are ordinary, the later ones are edge cases.
    private func scene(_ index: Int, for option: String) -> Scene {
        let isMale = index % 2 == 0
        var scene = Scene()
        scene.profile = UserProfile(
            age: [22, 31, 45, 58, 67, 74][index % 6], weightKg: isMale ? [68, 82, 95, 110][index % 4] : [52, 63, 74, 88][index % 4],
            heightCm: isMale ? 180 : 166, sex: isMale ? .male : .female, goal: Goal.allCases[index % Goal.allCases.count],
            experience: Experience.allCases[index % 3], daysPerWeek: UserProfile.daysChoices[(index / 2) % 4],
            limitations: [], preferredSplit: index % 3 == 0 ? .fullBody : .upperLower)
        scene.sessions = [0, 1, 2, 3, 5, 8, 10, 4, 6, 7][index % 10]
        scene.effort = scene.sessions == 0 ? nil : Effort.allCases[index % 3]
        scene.last = index % 4 == 3 ? .fewerReps : .asPlanned
        switch index {
        case 10: (scene.first, scene.tags) = ([.shorter(minutes: 20)], ["two exercises only"]); scene.sessions = 4
        case 11:
            (scene.confirmsBar, scene.tags) = (true, ["barbell"]); scene.profile.experience = .advanced; scene.profile.sex = .male;
            scene.profile.weightKg = 90; scene.sessions = 6; scene.effort = .right
        case 12:
            (scene.confirmsBar, scene.tags) = (true, ["barbell"]); scene.profile.experience = .intermediate; scene.sessions = 9;
            scene.effort = .easy
        case 13: scene.tags = ["assisted exercise"]; scene.sessions = 4; scene.effort = .easy
        case 14:
            scene.tags = ["assisted exercise", "protected area"]; scene.profile.limitations = [.knee]; scene.sessions = 3;
            scene.effort = .hard
        case 15: scene.tags = ["easier week"]; scene.sessions = scene.profile.daysPerWeek * (PlanConstants.weeksInTrainingBlock - 1)
        case 16:
            scene.tags = ["easier week", "last session of the block"];
            scene.sessions = scene.profile.daysPerWeek * PlanConstants.weeksInTrainingBlock - 1
        case 17: scene.tags = ["protected area"]; scene.profile.limitations = [.shoulder, .lowerBack]
        case 18: scene.tags = ["protected area", "all areas"]; scene.profile.limitations = Set(Limitation.allCases)
        case 19: (scene.repeats, scene.tags) = (true, ["repeated tap"]); scene.sessions = 4; scene.effort = .right
        case 9: (scene.first, scene.tags) = ([.tired, .sore(.legs)], ["after other answers"])
        default: break
        }
        return scene
    }

    private func make(
        _ id: Int, _ name: String, _ scene: Scene, _ index: Int, _ choose: (Int, TrainingScenario, AdjustViewModel) -> Choice?
    ) async throws -> Case? {
        let workoutBuilder = workoutBuilder, editor = editor
        var plan = TrainingPlan(profile: scene.profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: scene.profile))
        if scene.tags.contains("assisted exercise") {
            for (old, new) in [("lat-pulldown", "assisted-pull-up"), ("incline-dumbbell-press", "assisted-dip")] {
                plan = editor.changing([.replace(old, with: new)], in: plan, history: [], on: .distantPast) ?? plan
            }
        }
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory(), plan: plan, editor: editor) {
            plan, history, _ in
            workoutBuilder.predictions(plan: plan, history: history, now: history.first?.finishedAt ?? .distantPast)
        }
        if scene.confirmsBar {
            await user.store.answerEmptyBarQuestions(Dictionary(uniqueKeysWithValues: user.store.emptyBarQuestions.map { ($0.id, true) }))
        }
        for _ in 0..<scene.sessions { try await user.train(spare: scene.spare, platesUp: Self.platesUp) }
        if var last = user.store.workouts.first {
            last.effort = scene.effort
            if scene.last == .fewerReps {
                for exercise in last.exercises.indices {
                    for set in last.exercises[exercise].sets.indices {
                        last.exercises[exercise].sets[set].count = max(1, last.exercises[exercise].sets[set].count - 3)
                    }
                }
            }
            _ = await user.store.update(last)
        }
        let model = AdjustViewModel(store: user.store, workoutBuilder: workoutBuilder, editor: editor) { user.date }
        var applied: [String] = []
        for option in scene.first {
            if case .propose(let proposal) = model.result(for: option), await model.apply(option, proposal) {
                applied.append(label(option))
            }
        }
        guard let choice = choose(index, user, model) else { return nil }
        if scene.repeats, case .adjust(let option) = choice, case .propose(let proposal) = model.result(for: option),
            await model.apply(option, proposal)
        {
            applied.append(label(option))
        }

        let before = user.store.plan, history = user.store.workouts
        let english = AppLanguage.english.locale
        var after: TrainingPlan?, notes: [AdjustNote] = [], changes: [PlanChange] = [], shown: String
        switch choice {
        case .adjust(let option):
            shown = label(option)
            switch model.result(for: option) {
            case .propose(let proposal):
                (after, changes) = (proposal.after, proposal.changes)
                notes = proposal.notes + (name == "swap-because-it-hurts" ? [.pain] : [])
            case .say(let said): notes = [said]
            }
        case .days(let days):
            shown = "days \(days)"
            let settings = PlanSettingsViewModel(store: user.store, catalog: workoutBuilder.catalog) { user.date }
            settings.profile.daysPerWeek = days
            (after, changes) = (settings.preview, [.days(days)])
        case .split(let split):
            shown = "split \(split)"
            let settings = PlanSettingsViewModel(store: user.store, catalog: workoutBuilder.catalog) { user.date }
            settings.profile.preferredSplit = split
            (after, changes) = (settings.preview, [.split(split)])
        }
        let last = history.first
        let uses = Set(before.schedule.days.flatMap(\.exercises).compactMap { workoutBuilder.catalog[$0.exerciseID]?.load })
        let tags =
            scene.tags.filter { $0 != "barbell" && $0 != "assisted exercise" } + (uses.contains(.barbell) ? ["barbell"] : [])
            + (uses.contains(.assistance) ? ["assisted exercise"] : [])
        return Case(
            id: id, option: name, tags: tags, profile: Profile(before.profile),
            log: Log(
                sessions: history.count, block: before.block, week: user.store.progress.currentWeek, lastEffort: last?.effort?.rawValue,
                lastResult: last == nil ? nil : scene.last.rawValue, repsLeftAfterMiddleSet: last == nil ? nil : scene.spare?.rawValue,
                lastSession: (last?.exercises ?? []).map { Done(exercise: $0.exerciseID, sets: $0.sets) }),
            appliedBefore: applied, choice: shown, outcome: after == nil ? "message only" : "change offered",
            reasonIDs: notes.map { "\($0)" },
            reasons: (after.map { after in
                changes.compactMap { $0.reason(from: before, to: after, catalog: workoutBuilder.catalog)?.string(in: english) }
            } ?? [])
                + (after.map { PlanChange.coverage(of: changes, in: $0.schedule, catalog: workoutBuilder.catalog, locale: english) } ?? [])
                + notes.map { $0.text.string(in: english) },
            sessionWithoutLimit: next(withoutLimit(before), history, user),
            sessionBefore: next(before, history, user), sessionAfter: after.flatMap { next($0, history, user) },
            planBefore: schedule(before), planAfter: after.map(schedule))
    }

    private func label(_ option: AdjustOption) -> String {
        switch option {
        case .shorter(let minutes): "shorter \(minutes)"
        case .sore(let area): "sore \(area.rawValue)"
        case .hurts(let area): "hurts \(area.rawValue)"
        case .swap(let old, let new): "swap \(old) -> \(new)"
        case .focus(let muscle): "focus \(muscle.rawValue)"
        case .skip(let id): "leave out \(id) next time"
        case .lighten(let id): "make \(id) easier next time"
        case .tired, .stillIll, .recovered, .tooEasy, .tooHard: "\(option)"
        }
    }

    private func withoutLimit(_ plan: TrainingPlan) -> TrainingPlan {
        var plan = plan
        plan.adjustments.removeAll(where: \.kind.isTime)
        return plan
    }

    /// The next workout as the app would open it.
    private func next(_ plan: TrainingPlan, _ history: [WorkoutLog], _ user: TrainingScenario) -> ReportedWorkout? {
        guard let day = BlockProgress(plan: plan, workouts: history).nextDay else { return nil }
        let loadReduction = workoutBuilder.loadReduction(plan: plan, history: history, now: user.date)
        let session = workoutBuilder.workout(day, plan: plan, loadReduction: loadReduction)
        let targets = workoutBuilder.weightSuggestions(
            for: session, plan: plan, history: history, loadReduction: loadReduction, now: user.date)
        return ReportedWorkout(
            day: session.id, minutes: session.estimatedMinutes, sets: session.exercises.map(\.sets).reduce(0, +),
            reasons: workoutBuilder.reasons(for: day, plan: plan, loadReduction: loadReduction).map {
                $0.text.string(in: AppLanguage.english.locale)
            },
            exercises: session.exercises.map { item($0, targets[$0.exerciseID]) })
    }

    private func schedule(_ plan: TrainingPlan) -> Plan {
        Plan(
            block: plan.block, daysPerWeek: plan.profile.daysPerWeek, split: "\(plan.profile.split)",
            protected: plan.profile.limitations.map(\.rawValue).sorted(),
            days: plan.schedule.days.map { day in
                ReportedWorkout(
                    day: day.id, minutes: workoutBuilder.workout(day, plan: plan, loadReduction: nil).estimatedMinutes,
                    sets: day.exercises.map(\.sets).reduce(0, +), reasons: [], exercises: day.exercises.map { item($0, nil) })
            })
    }

    private func item(_ item: PlannedExercise, _ target: WeightSuggestion?) -> Item {
        Item(
            exercise: item.exerciseID, sets: item.sets, from: item.target.lowerBound, to: item.target.upperBound,
            unit: workoutBuilder.catalog[item.exerciseID]?.isTimed == true ? "seconds" : "reps", restSeconds: item.restSeconds,
            repsInReserve: item.repsInReserve,
            target: target?.count, weightKg: target?.weightKg, weightReason: target.map { "\($0.reason)" },
            mode: target.map { "\($0.mode)" },
            rows: target.map { $0.sets.map { Row(kind: "\($0.kind)", count: $0.count, weightKg: $0.weightKg) } })
    }
}
