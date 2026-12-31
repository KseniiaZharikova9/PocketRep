import Testing
@testable import PocketRep

@MainActor
struct AppCoordinatorTests {
    private func model(_ repository: FakeRepository, openFailures: Int = 0) -> AppCoordinator {
        let opener = FlakyOpener(failures: openFailures, repository: repository)
        return AppCoordinator(openStore: { try await opener.open() }, canRun: { _, _ in true }, logger: .test)
    }

    @Test func startsWithOnboardingWhenNothingIsSaved() async {
        let model = model(FakeRepository())
        await model.start()
        #expect(model.phase == .onboarding)
        #expect(model.error == nil)
    }

    @Test func aStoreThatCannotOpenShowsTheStorageScreenAndKeepsTheData() async throws {
        let plan = try TrainingPlan.sample()
        let repository = FakeRepository(plan: plan)
        let model = model(repository, openFailures: 2)

        await model.start()
        #expect(model.phase == .storageUnavailable)
        await model.retry()
        #expect(model.phase == .storageUnavailable)
        #expect(await repository.plan == plan)

        await model.retry()
        #expect(model.phase == .ready(plan))
        #expect(await repository.startOverCount == 0)
    }

    @Test func anUnreadableProgramLeadsToOnboardingWithoutClearingTheStore() async {
        let repository = FakeRepository(fails: true)
        let model = model(repository)
        await model.start()
        #expect(model.phase == .onboarding)
        #expect(model.error == .savedPlanUnreadable)
        #expect(await repository.startOverCount == 0)
    }

    @Test func acceptSavesAndStartingOverSetsAside() async throws {
        let plan = try TrainingPlan.sample()
        let repository = FakeRepository()
        let model = model(repository)
        await model.start()
        await model.accept(plan)
        #expect(model.phase == .ready(plan))
        #expect(await repository.plan == plan)
        await model.startOver()
        #expect(model.phase == .onboarding)
        #expect(await repository.plan == nil)
    }

    @Test func failedSaveAndStartOverAreReported() async throws {
        let plan = try TrainingPlan.sample()
        let model = model(FakeRepository(fails: true))
        await model.start()
        await model.accept(plan)
        #expect(model.phase == .ready(plan))
        #expect(model.error == .planNotSaved)
        await model.startOver()
        #expect(model.phase == .ready(plan))
        #expect(model.error == .planNotSetAside)
        await model.bringBack()
        #expect(model.phase == .ready(plan))
        #expect(model.error == .planNotBroughtBack)
    }
}
