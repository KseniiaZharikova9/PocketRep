#if DEBUG
    import Foundation
    import SwiftData

    /// A made-up user in memory, for UI tests. The saved data and the language of the app are never opened.
    struct SampleTraining {
        let daysPerWeek: Int
        let finishedWorkouts: Int
        let daysSinceLastWorkout: Int?
        let repsInReserveAnswer: RepsInReserveAnswer?
        let language: AppLanguage
        let story: SampleStory
        let restInSeconds: Int?
        let asksAboutDiagnostics: Bool

        /// Nil in a normal start.
        init?(environment: [String: String]) {
            guard let days = environment[SampleKey.days.rawValue].flatMap(Int.init) else { return nil }
            daysPerWeek = days
            finishedWorkouts = environment[SampleKey.finishedWorkouts.rawValue].flatMap(Int.init) ?? 0
            daysSinceLastWorkout = environment[SampleKey.daysSinceLastWorkout.rawValue].flatMap(Int.init)
            repsInReserveAnswer = environment[SampleKey.repsInReserve.rawValue].flatMap(Int.init).flatMap(
                RepsInReserveAnswer.init(rawValue:))
            language = environment[SampleKey.language.rawValue].flatMap(AppLanguage.init(identifier:)) ?? .english
            story = environment[SampleKey.story.rawValue].flatMap(SampleStory.init(rawValue:)) ?? .asPlanned
            restInSeconds = environment[SampleKey.restInSeconds.rawValue].flatMap(Int.init)
            asksAboutDiagnostics = environment[SampleKey.asksAboutDiagnostics.rawValue] != nil
        }

        @MainActor func dependencies() -> AppDependencies {
            let settings = LanguageService(store: ChosenLanguage(identifier: language.rawValue)), sample = self
            return .make(language: settings, diagnostics: diagnostics, logger: ConsoleLogger()) { try await sample.openStore() }
        }

        @MainActor private var diagnostics: DiagnosticsService {
            DiagnosticsService(
                connection: asksAboutDiagnostics ? NoConnection() : nil, store: NoAnswerYet(), countries: SampleCountry())
        }

        @MainActor private func openStore() async throws -> any TrainingRepository {
            let repository = SwiftDataTrainingRepository(modelContainer: try .training(ModelConfiguration(isStoredInMemoryOnly: true)))
            let tools = AppDependencies.make(
                language: LanguageService(store: ChosenLanguage(identifier: language.rawValue)), diagnostics: diagnostics,
                logger: ConsoleLogger()
            ) { repository }
            let profile = UserProfile(experience: story.experience, daysPerWeek: daysPerWeek)
            let schedule = try await tools.generator.generateSchedule(for: profile)
            var plan = story.plan(TrainingPlan(profile: profile, schedule: schedule), editor: tools.editor, catalog: tools.catalog)
            if let restInSeconds { plan.schedule = plan.schedule.resting(restInSeconds) }
            try await repository.save(plan)
            let store = tools.makeStore(plan, repository: repository)
            await store.load()
            let pause = story.hoursBetweenWorkouts * TimeConstants.secondsPerHour
            let sinceLastWorkout = daysSinceLastWorkout.map { Double($0) * TimeConstants.secondsPerDay } ?? pause
            for index in 0..<finishedWorkouts {
                let date = Date.now.addingTimeInterval(-Double(finishedWorkouts - 1 - index) * pause - sinceLastWorkout)
                let workoutCoordinator = WorkoutCoordinator(store: store, workoutBuilder: tools.workoutBuilder, alerts: tools.restAlerts) {
                    date
                }
                if store.progress.currentWeek == nil { await store.startNextBlock() }
                guard let day = store.progress.nextDay,
                    await workoutCoordinator.logForgotten(day, on: date, repsInReserveAnswer: repsInReserveAnswer)
                else { break }
            }
            for workout in story.told(try await repository.workouts(), catalog: tools.catalog) { try await repository.update(workout) }
            return repository
        }
    }

    extension WeekSchedule {
        fileprivate func resting(_ seconds: Int) -> WeekSchedule {
            WeekSchedule(
                days: days.map { day in
                    day.with(
                        day.exercises.map { exercise in
                            var exercise = exercise
                            exercise.restSeconds = seconds
                            return exercise
                        })
                })
        }
    }

    extension SampleStory {
        private enum Numbers {
            static let hoursBetweenWorkouts = 48.0
            static let hoursInMonthsOfTraining = 72.0
            static let hoursInHalfAYear = 132.0
            static let reps = 10
            static let mostRepsWithoutHelp = 20
            static let kilogramsMoreEachTime = 1.0
            static let assistedPullUp = "assisted-pull-up"
        }

        var experience: Experience {
            switch self {
            case .asPlanned, .standstill, .halfYear: .intermediate
            case .readyForNextLevel, .withoutHelp: .beginner
            }
        }

        var hoursBetweenWorkouts: Double {
            switch self {
            case .asPlanned, .standstill, .withoutHelp: Numbers.hoursBetweenWorkouts
            case .readyForNextLevel: Numbers.hoursInMonthsOfTraining
            case .halfYear: Numbers.hoursInHalfAYear
            }
        }

        fileprivate func plan(_ plan: TrainingPlan, editor: any TrainingPlanEditing, catalog: ExerciseCatalog) -> TrainingPlan {
            guard self == .withoutHelp,
                !plan.schedule.days.flatMap(\.exercises).contains(where: { $0.exerciseID == Numbers.assistedPullUp })
            else { return plan }
            for day in plan.schedule.days {
                if let back = day.exercises.first(where: { catalog[$0.exerciseID]?.mainMuscle == .back }) {
                    return editor.replacing(back.exerciseID, with: Numbers.assistedPullUp, onDay: day.id, in: plan)
                }
            }
            return plan
        }

        /// The same workouts with the results of the story.
        fileprivate func told(_ workouts: [WorkoutLog], catalog: ExerciseCatalog) -> [WorkoutLog] {
            guard self != .asPlanned, self != .halfYear else { return [] }
            var first: [Exercise.ID: Double] = [:], times: [Exercise.ID: Int] = [:]
            return workouts.sorted { $0.finishedAt < $1.finishedAt }.map { workout in
                var workout = workout
                for index in workout.exercises.indices {
                    let id = workout.exercises[index].exerciseID, time = times[id, default: 0]
                    times[id] = time + 1
                    guard let weight = first[id] ?? workout.exercises[index].sets.compactMap(\.weightKg).max() else { continue }
                    first[id] = weight
                    let needsNoHelp = self == .withoutHelp && id == Numbers.assistedPullUp
                    let isRising = self != .standstill && catalog[id]?.load != .assistance
                    let set = SetLog(
                        count: needsNoHelp ? Numbers.mostRepsWithoutHelp : Numbers.reps,
                        weightKg: needsNoHelp ? 0 : weight + (isRising ? Double(time) * Numbers.kilogramsMoreEachTime : 0))
                    workout.exercises[index].sets = workout.exercises[index].sets.map { _ in set }
                }
                return workout.corrected(at: workout.finishedAt)
            }
        }
    }

    private struct NoConnection: DiagnosticsConnecting {
        func start() {}
        func stop() {}
    }

    private struct NoAnswerYet: DiagnosticsConsentStoring {
        func load() -> Bool? { nil }
        func save(_ isAllowed: Bool) {}
    }

    private struct SampleCountry: StoreCountryReading {
        private static let code = "GEO"
        func lastKnown() -> String? { Self.code }
        func current() async -> String? { Self.code }
    }

    private struct ChosenLanguage: LanguageStoring {
        let identifier: String
        func load() -> String? { identifier }
        func loadPhoneLanguage() -> String? { nil }
        func save(_ identifier: String) {}
    }
#endif
