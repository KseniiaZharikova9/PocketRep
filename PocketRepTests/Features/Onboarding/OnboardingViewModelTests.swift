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

    @Test func aPlanIsHandedOver() async throws {
        let schedule = try TrainingPlan.sample().schedule
        let (model, completed) = await run(.success(schedule))
        #expect(completed.map(\.schedule) == [schedule])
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
        await coordinator.finish(.training, onLastStep: model.createPlan)
        #expect(coordinator.path == [.aboutYou, .training, .setup])
        #expect(completed.isEmpty)
        await coordinator.finish(.setup, onLastStep: model.createPlan)
        #expect(completed.count == 1)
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
