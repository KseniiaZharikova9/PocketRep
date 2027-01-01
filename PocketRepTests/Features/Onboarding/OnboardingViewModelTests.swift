import Testing
@testable import PocketRep

@MainActor
struct OnboardingViewModelTests {
    private func run(_ result: Result<WeekSchedule, any Error>) async -> (OnboardingViewModel, [TrainingPlan]) {
        var completed: [TrainingPlan] = []
        let model = OnboardingViewModel(generator: FakeGenerator(result: result), logger: .test) { completed.append($0) }
        await model.createPlan()
        return (model, completed)
    }

    @Test func aPlanIsShownFirst() async throws {
        let schedule = try TrainingPlan.sample().schedule
        let (model, completed) = await run(.success(schedule))
        #expect(completed.isEmpty && model.plan?.schedule == schedule)
        #expect(model.error == nil)
        #expect(!model.isGenerating)
    }

    @Test func errorsAreTypedAndNothingIsHandedOver() async {
        let (known, first) = await run(.failure(PlanError.profileOutOfRange))
        #expect(known.error == .profileOutOfRange)
        let (unknown, second) = await run(.failure(FakeError()))
        #expect(unknown.error == .generationFailed)
        #expect(first.isEmpty && second.isEmpty)
    }

    @Test func cancellationIsNotAnError() async {
        let (model, completed) = await run(.failure(CancellationError()))
        #expect(model.error == nil)
        #expect(completed.isEmpty)
        #expect(!model.isGenerating)
    }

    @Test func stepsOpenInOrderAndTheLastOneMakesThePlan() async throws {
        var completed: [TrainingPlan] = []
        let model = OnboardingViewModel(generator: FakeGenerator(result: .success(try TrainingPlan.sample().schedule)), logger: .test) {
            completed.append($0)
        }
        let coordinator = OnboardingCoordinator()
        #expect(coordinator.path.isEmpty)
        coordinator.start()
        #expect(coordinator.path == [.aboutYou])
        await coordinator.finish(.aboutYou, onLastStep: model.createPlan)
        #expect(coordinator.path == [.aboutYou, .training])
        #expect(completed.isEmpty)
        await coordinator.finish(.training, onLastStep: model.createPlan)
        // The plan is shown first, and opened with a tap.
        #expect(completed.isEmpty && model.plan != nil)
        await model.openPlan()
        #expect(completed == [model.plan])
        model.changeAnswers()
        #expect(model.plan == nil)
    }

    @Test func nothingIsAnsweredForTheUser() {
        let model = OnboardingViewModel(generator: FakeGenerator(result: .failure(FakeError())), logger: .test) { _ in }
        #expect(model.sex == nil && model.goal == nil && model.experience == nil)
        #expect(!model.isComplete(.aboutYou) && !model.isComplete(.training))
        model.choose(.female)
        for question in [OnboardingViewModel.Question.age, .height] { model.confirm(question) }
        #expect(!model.isComplete(.aboutYou))
        model.confirm(.weight)
        model.choose(.muscle)
        model.choose(.beginner)
        #expect(OnboardingStep.allCases.allSatisfy(model.isComplete) && model.sex == .female)
    }

    /// Nobody is asked for the number of workouts. It is the number of days.
    @Test func theDaysDecideHowManyWorkoutsAWeekHas() async throws {
        var saved: Set<Weekday>?
        let model = OnboardingViewModel(
            generator: FakeGenerator(result: .success(try TrainingPlan.sample().schedule)), logger: .test, saveTrainingDays: { saved = $0 }
        ) { _ in }
        #expect(model.trainingDays == [.monday, .wednesday, .friday] && model.profile.daysPerWeek == 3)
        model.choose(.muscle)
        model.choose(.beginner)
        #expect(model.isComplete(.training))
        for day in [Weekday.monday, .wednesday] { model.toggle(day) }
        #expect(model.trainingDays.trainingDaysProblem == .tooFew && !model.isComplete(.training))
        for day in [Weekday.monday, .tuesday, .thursday, .saturday, .sunday] { model.toggle(day) }
        #expect(model.trainingDays.trainingDaysProblem == .tooMany && !model.isComplete(.training))
        for day in [Weekday.saturday, .sunday] { model.toggle(day) }
        #expect(model.isComplete(.training) && model.profile.daysPerWeek == 4 && model.profile.split == .upperLower)
        model.profile.preferredSplit = .fullBody
        await model.createPlan()
        #expect(saved == nil && model.plan?.profile.split == .fullBody)
        await model.openPlan()
        #expect(saved == [.monday, .tuesday, .thursday, .friday])
    }

    @Test func aNewStartRemembersTheDays() {
        for (earlier, expected) in [
            ([Weekday.tuesday, .sunday], [Weekday.tuesday, .sunday]), ([.monday], [.monday, .wednesday, .friday]),
        ] {
            let model = OnboardingViewModel(
                generator: FakeGenerator(result: .failure(FakeError())), logger: .test, trainingDays: Set(earlier)
            ) { _ in }
            #expect(model.trainingDays == Set(expected) && model.profile.daysPerWeek == expected.count)
        }
    }

    @Test func aDoubleTapOpensOneStep() async {
        let coordinator = OnboardingCoordinator()
        coordinator.start()
        coordinator.start()
        for _ in 1...2 { await coordinator.finish(.aboutYou) { Issue.record("not the last step") } }
        #expect(coordinator.path == [.aboutYou, .training])
        coordinator.path.removeLast()
        #expect(coordinator.path == [.aboutYou])
    }

    @Test func everyTabKeepsItsOwnPathAndADoubleTapOpensOneScreen() {
        let today = TodayCoordinator(), plan = PlanCoordinator(), history = HistoryCoordinator()
        let first = PlanRoute.workout(WorkoutPosition(block: 1, week: 2, day: 1)),
            sameDayLater = PlanRoute.workout(WorkoutPosition(block: 1, week: 3, day: 1))
        for route in [.allWeeks, first, first] { plan.open(route) }
        #expect(plan.path == [.allWeeks, first] && today.path.isEmpty && history.path.isEmpty)
        plan.path.removeLast()
        plan.open(sameDayLater)
        #expect(plan.path == [.allWeeks, sameDayLater])
        today.present(.adjustment)
        today.present(.planSettings)
        #expect(today.sheet == .planSettings && plan.sheet == nil)
    }

    @Test func choicesToggleAndAChangedAnswerClearsTheError() async {
        let (model, _) = await run(.failure(PlanError.profileOutOfRange))
        #expect(model.error != nil)
        model.toggle(.knee)
        #expect(model.error == nil)
        model.toggle(.knee)
        #expect(model.profile.limitations.isEmpty)
        model.toggle(.knee)
        #expect(model.profile.limitations == [.knee])
    }

    @Test func everyValueInThePickersIsSupported() {
        let start = UserProfile()
        #expect(UserProfile.ageChoices.contains(start.age))
        #expect(UserProfile.weightChoices.contains(start.weightKg))
        #expect(UserProfile.heightChoices.contains(start.heightCm))
        #expect(UserProfile.weightChoices.last == PersonalDataLimits.weightInKg.upperBound)
        #expect(UserProfile.heightChoices.last == PersonalDataLimits.heightInCm.upperBound)
    }
}
