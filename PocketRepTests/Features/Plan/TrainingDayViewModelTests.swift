import Testing
@testable import PocketRep

struct TrainingDayViewModelTests {
    /// Every week has the same days, so the week has to change what is shown.
    @Test(arguments: UserProfile.daysChoices)
    func aLaterWeekShowsItsOwnPlan(days: Int) throws {
        let plan = try TrainingPlan.sample(UserProfile(experience: .intermediate, daysPerWeek: days)),
            workoutBuilder = try NextWorkoutBuilder.test()
        for day in plan.schedule.days {
            let models = (1...PlanConstants.weeksInTrainingBlock).map {
                TrainingDayViewModel(day: day, week: $0, plan: plan, history: [], workoutBuilder: workoutBuilder, now: .now)
            }
            #expect(models.map(\.week) == Array(1...PlanConstants.weeksInTrainingBlock))
            #expect(models.map(\.isLater) == [false, true, true, true, true, true])
            #expect(
                models.dropFirst().allSatisfy { $0.rows.allSatisfy { $0.weightSuggestion == nil } }
                    && models[0].rows.allSatisfy { $0.weightSuggestion != nil })
            #expect(models.allSatisfy { $0.rows.map(\.exercise.id) == day.exercises.map(\.exerciseID) })
            func sets(_ week: Int) -> Int { models[week - 1].rows.map(\.planned.sets).reduce(0, +) }
            #expect(
                sets(5) == sets(1) && sets(6) == sets(5) && models[5].loadReduction?.reason == .lighterWeek
                    && models[4].loadReduction == nil)
        }
    }

    @Test func rowsSkipUnknownExercises() throws {
        let items = ["goblet-squat", "made-up"].map {
            PlannedExercise(exerciseID: $0, sets: 3, target: 8...12, restSeconds: 90, repsInReserve: 3)
        }
        let model = try TrainingDayViewModel(
            day: TrainingDay(id: 1, focus: .fullBody, exercises: items), plan: try .sample(), history: [], workoutBuilder: .test(),
            now: .now)
        #expect(model.rows.map(\.id) == ["goblet-squat"])
    }
}
