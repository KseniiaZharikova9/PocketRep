import Foundation
import Testing
@testable import PocketRep

/// The first weeks of invented people, made by the real code, for a person to read.
@MainActor
struct FirstWorkoutCases {
    struct Person: Encodable {
        let sex: String, age: Int, weightKg: Double, heightCm: Double, level: String, goal: String, daysPerWeek: Int, split: String,
            protected: [String]
    }

    struct WalkLine: Encodable {
        let minutes: Int, speedKmh: Double
        init(_ walk: Walk) { (minutes, speedKmh) = (walk.minutes, walk.speedKmh) }
    }

    struct Item: Encodable {
        let exercise: String, sets: Int, from: Int, to: Int, unit: String, restSeconds: Int, repsInReserve: Int, load: String
        /// As it is on the screen: per side, per hand, on the stack or of help.
        let shownKg: Double?, shownAs: String?, start: String?, note: String?
        /// Every set as the screen has it, the warm-up first.
        let rows: [Row]
        /// Rising when the last set is heavier, once the exercise is known.
        let mode: String?
    }

    struct Row: Encodable { let name: String, text: String, count: Int, weightKg: Double? }

    struct ReportedWorkout: Encodable { let day: Int, totalMinutes: Int, walkBefore: WalkLine?, exercises: [Item], walkAfter: WalkLine? }
    struct Case: Encodable {
        let id: Int, person: Person, firstWeek: [ReportedWorkout], repsLeftAfterMiddleSet: Int, laterWeeks: [LaterWeek]
    }
    struct LaterWeek: Encodable { let week: Int, sessions: [ReportedWorkout] }

    /// Up to the week before the lighter one.
    private static let laterWeeks = 2..<PlanConstants.weeksInTrainingBlock
    private static let spare = RepsInReserveAnswer.two
    private static let platesUp = 6

    let workoutBuilder: NextWorkoutBuilder
    let planBuilder: TrainingPlanBuilder

    init() throws {
        workoutBuilder = try .test()
        planBuilder = TrainingPlanBuilder(rules: try .test())
    }

    /// Both sexes, three levels, three ages, and by turns light or heavy, full body or a split.
    static let people: [UserProfile] = {
        var people: [UserProfile] = []
        for sex in Sex.allCases {
            for experience in Experience.allCases {
                for age in [25, 55, 70] {
                    let isHeavy = people.count.isMultiple(of: 2), isMale = sex == .male
                    people.append(
                        UserProfile(
                            age: age, weightKg: isMale ? (isHeavy ? 105 : 62) : (isHeavy ? 92 : 48), heightCm: isMale ? 180 : 166, sex: sex,
                            goal: Goal.allCases[people.count % Goal.allCases.count], experience: experience,
                            daysPerWeek: (people.count / 2).isMultiple(of: 2) ? 3 : 4))
                }
            }
            // The two known people, a sore knee, and a split with three days.
            people.append(
                UserProfile(age: sex == .male ? 30 : 28, weightKg: sex == .male ? 80 : 60, heightCm: sex == .male ? 180 : 166, sex: sex))
            people.append(
                UserProfile(
                    age: 40, weightKg: sex == .male ? 85 : 65, heightCm: 172, sex: sex, experience: .intermediate, limitations: [.knee]))
            people.append(
                UserProfile(
                    age: 35, weightKg: sex == .male ? 78 : 58, heightCm: 172, sex: sex, goal: .muscle, experience: .advanced,
                    daysPerWeek: 3, preferredSplit: .upperLower))
        }
        return people
    }()

    func all() async throws -> [Case] {
        let now = Date(timeIntervalSince1970: 1_800_000_000), locale = AppLanguage.english.locale
        var cases: [Case] = []
        for (index, profile) in Self.people.enumerated() {
            let plan = TrainingPlan(profile: profile, schedule: try planBuilder.makeSchedule(for: profile))
            let loadReduction = workoutBuilder.loadReduction(plan: plan, history: [], now: now)
            let sessions = plan.schedule.days.map { day in
                let session = workoutBuilder.workout(day, plan: plan, loadReduction: loadReduction)
                let targets = workoutBuilder.weightSuggestions(
                    for: session, plan: plan, history: [], loadReduction: loadReduction, now: now)
                return ReportedWorkout(
                    day: day.id, totalMinutes: session.estimatedMinutes, walkBefore: session.walks?.before.map(WalkLine.init),
                    exercises: session.exercises.compactMap { item in
                        workoutBuilder.catalog[item.exerciseID].map { self.item(item, $0, targets[item.exerciseID], locale) }
                    },
                    walkAfter: session.walks?.after.map(WalkLine.init))
            }
            cases.append(
                Case(
                    id: index + 1,
                    person: Person(
                        sex: profile.sex.rawValue, age: profile.age, weightKg: profile.weightKg, heightCm: profile.heightCm,
                        level: "\(profile.experience)",
                        goal: profile.goal.rawValue, daysPerWeek: profile.daysPerWeek, split: profile.split.rawValue,
                        protected: profile.limitations.map(\.rawValue)),
                    firstWeek: sessions, repsLeftAfterMiddleSet: Self.spare.rawValue, laterWeeks: try await laterWeeks(plan, locale)))
        }
        return cases
    }

    /// Every set as suggested, and two repetitions left after every middle set.
    private func laterWeeks(_ plan: TrainingPlan, _ locale: Locale) async throws -> [LaterWeek] {
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory(), plan: plan)
        for _ in plan.schedule.days { try await user.train(spare: Self.spare, platesUp: Self.platesUp) }
        var weeks: [LaterWeek] = []
        for week in Self.laterWeeks {
            var sessions: [ReportedWorkout] = []
            for _ in plan.schedule.days {
                let next = try #require(user.store.progress.nextDay), history = user.store.workouts
                let loadReduction = workoutBuilder.loadReduction(plan: plan, history: history, now: user.date),
                    day = workoutBuilder.workout(next, plan: plan, loadReduction: loadReduction)
                let targets = workoutBuilder.weightSuggestions(
                    for: day, plan: plan, history: history, loadReduction: loadReduction, now: user.date)
                sessions.append(
                    ReportedWorkout(
                        day: day.id, totalMinutes: day.estimatedMinutes, walkBefore: day.walks?.before.map(WalkLine.init),
                        exercises: day.exercises.compactMap { item in
                            workoutBuilder.catalog[item.exerciseID].map { self.item(item, $0, targets[item.exerciseID], locale) }
                        },
                        walkAfter: day.walks?.after.map(WalkLine.init)))
                try await user.train(spare: Self.spare, platesUp: Self.platesUp)
            }
            weeks.append(LaterWeek(week: week, sessions: sessions))
        }
        return weeks
    }

    private func rows(_ sets: [PlannedSet], _ exercise: Exercise, _ locale: Locale) -> [Row] {
        let text = SetText(exercise, locale: locale), hasWarmUp = sets.first?.kind == .warmUp
        return sets.enumerated().map { place, set in
            Row(
                name: SetText.name(number: hasWarmUp ? place : place + 1, isWarmUp: set.kind == .warmUp).string(in: locale),
                text: text.line(count: set.count, weightKg: set.weightKg), count: set.count, weightKg: set.weightKg)
        }
    }

    private func item(_ item: PlannedExercise, _ exercise: Exercise, _ target: WeightSuggestion?, _ locale: Locale) -> Item {
        let text = LoadText(load: exercise.load, locale: locale)
        let weight = target?.weightKg
        return Item(
            exercise: exercise.id, sets: item.sets, from: item.target.lowerBound, to: item.target.upperBound,
            unit: exercise.isTimed ? "seconds" : "reps",
            restSeconds: item.restSeconds, repsInReserve: item.repsInReserve, load: exercise.load.rawValue,
            shownKg: weight.map { exercise.load.rules.entry == .perSide ? $0 / 2 : $0 },
            shownAs: exercise.usesWeight ? text.firstTitle.string(in: locale) : nil,
            start: exercise.usesWeight ? target?.text(for: exercise, locale: locale).string(in: locale) : nil,
            note: weight.flatMap { text.note(exercise, weightKg: $0)?.string(in: locale) },
            rows: rows(target?.sets ?? [], exercise, locale), mode: target.map { "\($0.mode)" })
    }
}
