import Foundation
@testable import MovementRanking
import Testing
@testable import PocketRep

/// Another order inside the same rules: main exercises and compounds first, and for beginners machines and light dumbbells first.
struct ScoredOrdering: ExerciseOrdering {
    /// Higher comes first.
    let score: @Sendable (Exercise) -> Double

    func ordered(_ allowed: [Exercise], for profile: UserProfile) -> [Exercise] {
        func rank(_ exercise: Exercise) -> [Double] {
            [
                exercise.role == .main ? 0 : 1, Double(exercise.pattern.movement.rawValue),
                profile.experience == .beginner ? -Double(exercise.equipment.planningPriority(for: .beginner).rawValue) : 0,
                -score(exercise),
            ]
        }
        return allowed.enumerated().sorted { lhs, rhs in
            (rank(lhs.element) + [Double(lhs.offset)]).lexicographicallyPrecedes(rank(rhs.element) + [Double(rhs.offset)])
        }.map(\.element)
    }
}

/// Pairs of first plans for a blind comparison of two orders. Only the choice and the order of the exercises differ.
struct PlanPairs {
    struct Profile: Codable, Hashable {
        let sex: String, age: Int, weightKg: Double, heightCm: Double, level: String, goal: String
        let daysPerWeek: Int, split: String, minutesPerSession: Int, protected: [String]
    }
    struct Item: Codable, Hashable { let exercise: String, sets: Int, from: Int, to: Int, unit: String }
    struct ReportedWorkout: Codable, Hashable { let day: Int, focus: String, exercises: [Item] }
    struct Pair: Codable { let id: Int, profile: Profile, a: [ReportedWorkout], b: [ReportedWorkout] }
    struct Key: Codable { let id: Int, today: String, new: String }
    struct Result { var pairs: [Pair] = [], key: [Key] = [], identical: [Profile] = [], impossible: [Profile] = [] }

    /// The same numbers every time, so a file can be made again.
    struct Numbers: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }

    private static let ages = [19, 24, 30, 38, 46, 55, 65, 68, 72, 75]
    private static let minutes = [20, 30, 40, 50, 60]
    private static let areas: [Set<Limitation>] = [
        [], [.knee], [.lowerBack], [.shoulder], [], [.knee, .lowerBack], [.knee, .shoulder], [.lowerBack, .shoulder],
    ]
    private static let attempts = 40

    let today: TrainingRules
    let new: TrainingRules

    func make(_ count: Int, seed: UInt64) -> Result {
        var numbers = Numbers(state: seed), result = Result()
        /// Every value about equally often, in a mixed order.
        func spread<Value>(_ values: [Value]) -> [Value] { (0..<count).map { values[$0 % values.count] }.shuffled(using: &numbers) }
        let levels = spread(Experience.allCases), sexes = spread(Sex.allCases), ages = spread(Self.ages), minutes = spread(Self.minutes)
        let goals = spread(Goal.allCases), sides = spread([true, false])
        var days = spread(UserProfile.daysChoices), areas = spread(Self.areas), splits = spread([TrainingSplit.fullBody, .upperLower])
        for index in 0..<count {
            for _ in 0..<Self.attempts {
                let isMale = sexes[index] == .male
                var profile = UserProfile()
                (profile.age, profile.sex, profile.experience, profile.goal) = (ages[index], sexes[index], levels[index], goals[index])
                profile.heightCm = Double((isMale ? 168...190 : 155...178).randomElement(using: &numbers) ?? 170)
                profile.weightKg = Double((isMale ? 62...105 : 50...90).randomElement(using: &numbers) ?? 70)
                (profile.daysPerWeek, profile.limitations, profile.preferredSplit) = (days[index], areas[index], splits[index])
                let person = describe(profile, minutes[index])
                // For the next try only these are drawn again. Level, sex, age, goal and time keep their spread.
                days[index] = UserProfile.daysChoices.randomElement(using: &numbers) ?? days[index]
                areas[index] = Self.areas.randomElement(using: &numbers) ?? areas[index]
                splits[index] = Bool.random(using: &numbers) ? .fullBody : .upperLower
                guard let old = sessions(profile, minutes: minutes[index], rules: today),
                    let other = sessions(profile, minutes: minutes[index], rules: new)
                else {
                    result.impossible.append(person)
                    continue
                }
                // Shortened, the two can keep a different number of sets. That would not be a fair comparison.
                guard
                    zip(old, other).allSatisfy({
                        $0.exercises.map(\.sets).reduce(0, +) == $1.exercises.map(\.sets).reduce(0, +)
                            && $0.exercises.count == $1.exercises.count
                    })
                else {
                    result.impossible.append(person)
                    continue
                }
                guard old != other else {
                    result.identical.append(person)
                    continue
                }
                let id = result.pairs.count + 1, isTodayFirst = sides[index]
                result.pairs.append(Pair(id: id, profile: person, a: isTodayFirst ? old : other, b: isTodayFirst ? other : old))
                result.key.append(Key(id: id, today: isTodayFirst ? "a" : "b", new: isTodayFirst ? "b" : "a"))
                break
            }
        }
        return result
    }

    private func describe(_ profile: UserProfile, _ minutes: Int) -> Profile {
        Profile(
            sex: profile.sex.rawValue, age: profile.age, weightKg: profile.weightKg, heightCm: profile.heightCm,
            level: "\(profile.experience)", goal: profile.goal.rawValue,
            daysPerWeek: profile.daysPerWeek, split: "\(profile.split)", minutesPerSession: minutes,
            protected: Limitation.allCases.filter(profile.limitations.contains).map(\.rawValue))
    }

    /// The plan as the app makes it, checked, with one dose for both sides, and shortened like a short workout in the app.
    private func sessions(_ profile: UserProfile, minutes: Int, rules: TrainingRules) -> [ReportedWorkout]? {
        guard let schedule = try? TrainingPlanBuilder(rules: rules).makeSchedule(for: profile) else { return nil }
        let dose = profile.goal.rules.standard
        let same = WeekSchedule(
            days: schedule.days.map { day in
                TrainingDay(
                    id: day.id, focus: day.focus,
                    exercises: day.exercises.map { item in
                        let isTimed = rules.catalog[item.exerciseID]?.isTimed == true
                        return PlannedExercise(
                            exerciseID: item.exerciseID, sets: item.sets, target: isTimed ? item.target : dose.reps,
                            restSeconds: dose.restSeconds,
                            repsInReserve: item.repsInReserve, confirmedLoadKg: item.confirmedLoadKg)
                    })
            })
        let validator = PlanValidator(rules: rules)
        guard validator.issues(in: schedule, for: profile).isEmpty, validator.issues(in: same, for: profile).isEmpty else { return nil }
        let workoutBuilder = NextWorkoutBuilder(rules: rules, predictor: PersonalAbilityAdapter()),
            plan = TrainingPlan(profile: profile, schedule: same)
        return same.days.map { day in
            let short = workoutBuilder.workout(day, plan: plan, loadReduction: LoadReduction(reason: .shorter, maxMinutes: minutes))
            return ReportedWorkout(
                day: day.id, focus: day.focus.rawValue,
                exercises: short.exercises.map {
                    Item(
                        exercise: $0.exerciseID, sets: $0.sets, from: $0.target.lowerBound, to: $0.target.upperBound,
                        unit: rules.catalog[$0.exerciseID]?.isTimed == true ? "seconds" : "reps")
                })
        }
    }
}
