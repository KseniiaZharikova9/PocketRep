import Testing
@testable import PocketRep

struct TrainingPlanBuilderTests {
    private let planBuilder: TrainingPlanBuilder
    private let validator: PlanValidator

    init() throws {
        let rules = try TrainingRules.test()
        planBuilder = TrainingPlanBuilder(rules: rules)
        validator = PlanValidator(rules: rules)
    }

    /// Every combination of the choices on the onboarding screen, for several body sizes and ages.
    static let profiles: [UserProfile] = {
        let limits: [Set<Limitation>] = [
            [], [.knee], [.lowerBack], [.shoulder], [.knee, .lowerBack],
            [.knee, .shoulder], [.lowerBack, .shoulder], [.knee, .lowerBack, .shoulder],
        ]
        let bodies: [(age: Int, weight: Double, height: Double)] = [
            (18, 35, 130), (30, 70, 170), (55, 120, 165), (90, 250, 220),
        ]
        var result: [UserProfile] = []
        for goal in Goal.allCases {
            for experience in Experience.allCases {
                for days in PersonalDataLimits.trainingDaysPerWeek {
                    for limit in limits {
                        for sex in Sex.allCases {
                            for body in bodies {
                                result.append(
                                    UserProfile(
                                        age: body.age, weightKg: body.weight, heightCm: body.height, sex: sex,
                                        goal: goal, experience: experience, daysPerWeek: days, limitations: limit
                                    ))
                                for split in TrainingSplit.choices(daysPerWeek: days) where split != .recommended(daysPerWeek: days) {
                                    result.append(result[result.count - 1])
                                    result[result.count - 1].preferredSplit = split
                                }
                            }
                        }
                    }
                }
            }
        }
        return result
    }()

    /// A day over the limit has given up every small exercise the week can do without, and the day says so.
    @MainActor @Test func aLongDayGivesUpItsLastSmallExercise() throws {
        let workoutBuilder = try NextWorkoutBuilder.test(), engine = TrainingPlanBuilder(rules: try .test())
        var shortened = 0
        for profile in FirstWorkoutCases.people {
            let plan = TrainingPlan(profile: profile, schedule: try engine.makeSchedule(for: profile))
            for day in plan.schedule.days {
                let session = workoutBuilder.workout(day, plan: plan, loadReduction: LoadReduction.combined([])),
                    left = day.leftOutForTime ?? []
                let full = session.with(session.exercises + left)
                #expect(
                    session.fits(minutes: PlanConstants.longestWorkoutWithWalksInMinutes)
                        || !session.exercises.contains { workoutBuilder.catalog[$0.exerciseID]?.muscle.isSmall == true })
                #expect(left.isEmpty || !full.fits(minutes: PlanConstants.longestWorkoutWithWalksInMinutes))
                let model = TrainingDayViewModel(day: day, plan: plan, history: [], workoutBuilder: workoutBuilder, now: .now)
                #expect(model.leftOutForTime.map(\.id) == left.map(\.exerciseID))
                shortened += left.count
            }
        }
        #expect(shortened > 0)
    }

    @Test func everyProfileGetsAValidPlan() throws {
        for profile in Self.profiles {
            let schedule = try planBuilder.makeSchedule(for: profile)
            let issues = validator.issues(in: schedule, for: profile)
            #expect(issues.isEmpty, "\(profile): \(issues)")
        }
    }

    @Test(arguments: [17, 91])
    func unsupportedAgeIsRejected(age: Int) {
        #expect(throws: PlanError.profileOutOfRange) {
            try planBuilder.makeSchedule(for: UserProfile(age: age))
        }
    }

    @Test func validatorRejectsInventedExercises() throws {
        let profile = UserProfile()
        let schedule = try planBuilder.makeSchedule(for: profile)
        let bad = [
            PlannedExercise(exerciseID: "made-up", sets: 3, target: 8...12, restSeconds: 90, repsInReserve: 3),
            PlannedExercise(exerciseID: "goblet-squat", sets: 3, target: 8...12, restSeconds: 90, repsInReserve: 3),
        ]
        let edited = WeekSchedule(days: [TrainingDay(id: 1, focus: .fullBody, exercises: bad)] + schedule.days.dropFirst())
        let issues = validator.issues(in: edited, for: profile)
        #expect(issues.contains(.unknownExercise("made-up")))
    }

    @Test func duplicateIDsInACatalogKeepTheFirstExercise() throws {
        let squat = try #require(try ExerciseCatalog.test()["goblet-squat"])
        #expect(ExerciseCatalog([squat, squat])["goblet-squat"]?.id == squat.id)
        #expect(Set((try ExerciseCatalog.test()).exercises.map(\.id)).count == (try ExerciseCatalog.test()).exercises.count)
    }

    @Test func anEmptyCatalogIsReportedInsteadOfCrashing() throws {
        let planBuilder = TrainingPlanBuilder(rules: try .test(catalog: ExerciseCatalog([])))
        #expect(throws: PlanError.noSafeExercise(.quads)) { try planBuilder.makeSchedule(for: UserProfile()) }
    }
}
