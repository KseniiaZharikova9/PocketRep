/// Fills one week place by place. It remembers the days before, so the week stays varied and complete.
struct WeekComposer {
    private typealias Day = (exercises: [Exercise], movements: Set<MovementName>)

    private let choices: [MuscleGroup: [ExerciseOption]]
    private let scoring: any MovementScoring
    private let request: ExerciseRequest
    private var timesUsed: [Exercise.ID: Int] = [:]
    private var timesTrained: [MovementName: Int] = [:]
    private var lastChoice: [MuscleGroup: ExerciseOption] = [:]

    init(choices: [MuscleGroup: [ExerciseOption]], scoring: any MovementScoring, request: ExerciseRequest) {
        self.choices = choices
        self.scoring = scoring
        self.request = request
    }

    mutating func day(_ muscles: [MuscleGroup]) throws(PlanError) -> [Exercise] {
        var day: Day = ([], [])
        var placesLeft = Dictionary(grouping: muscles) { $0 }.mapValues(\.count).filter { choices[$0.key]?.isEmpty == false }
        while !placesLeft.isEmpty {
            var choice = nextWish(for: placesLeft, on: day)
            if choice == nil { choice = try best(for: placesLeft, on: day) }
            guard let choice else { break }
            take(choice, for: &day)
            placesLeft[choice.exercise.muscle, default: 1] -= 1
            placesLeft = placesLeft.filter { $0.value > 0 }
        }
        // Every movement of the muscle is in the workout already: then a second exercise of one of them.
        for muscle in MuscleGroup.allCases {
            for _ in 0..<placesLeft[muscle, default: 0] {
                guard let second = secondExercise(for: muscle, on: day) else { break }
                day.exercises.append(second)
                timesUsed[second.id, default: 0] += 1
            }
        }
        return day.exercises
    }

    private mutating func take(_ choice: ExerciseOption, for day: inout Day) {
        day.exercises.append(choice.exercise)
        day.movements.insert(choice.movement)
        timesUsed[choice.exercise.id, default: 0] += 1
        timesTrained[choice.movement, default: 0] += 1
        lastChoice[choice.exercise.muscle] = choice
    }

    // MARK: One place

    /// What the user asked for comes once, before the model chooses.
    private func nextWish(for placesLeft: [MuscleGroup: Int], on day: Day) -> ExerciseOption? {
        request.wishes.included.lazy.filter { timesUsed[$0] == nil }
            .compactMap { id in choices.values.lazy.joined().first { $0.exercise.id == id } }
            .first { placesLeft[$0.exercise.muscle] != nil && !day.movements.contains($0.movement) }
    }

    private func best(for placesLeft: [MuscleGroup: Int], on day: Day) throws(PlanError) -> ExerciseOption? {
        let candidates = MuscleGroup.allCases.filter { placesLeft[$0] != nil }.flatMap { suitable(for: $0, on: day) }
        guard !candidates.isEmpty else { return nil }
        guard let scores = scoring.scores(for: request.profile, movements: day.movements, placesLeft: placesLeft) else {
            throw .generationFailed
        }
        let score = { (choice: ExerciseOption) in scores[choice.movement] ?? -.infinity }
        guard let highest = candidates.map(score).max() else { return nil }
        return candidates.filter { score($0) == highest }.min { rank($0).lexicographicallyPrecedes(rank($1)) }
    }

    /// The same exercise twice in a week, so its weight can grow, but not more often while there is another.
    private func rank(_ choice: ExerciseOption) -> [Int] {
        let id = choice.exercise.id
        return [isUsedUp(choice) ? 1 : 0, request.known.contains(id) ? 0 : 1, -timesUsed[id, default: 0], choice.place]
    }

    private func suitable(for muscle: MuscleGroup, on day: Day) -> [ExerciseOption] {
        let new = (choices[muscle] ?? []).filter { !day.movements.contains($0.movement) }
        let main = new.filter(\.isMain)
        guard !main.isEmpty else { return [] }
        // Protected areas can leave one main exercise. Then lighter ones take turns with it.
        let fresh = [main, new].map { $0.filter { !isUsedUp($0) } }.first { !$0.isEmpty } ?? main
        return fresh.preferring { !request.avoided.contains($0.exercise.id) }
            .preferring { WeekBalance.opens(day.exercises, with: $0.exercise) }
            .preferring { choice in lastChoice[muscle].map { WeekBalance.takesTurns(choice, after: $0) } ?? true }
            .preferring { timesTrained[$0.movement, default: 0] < PlanConstants.workoutsPerWeekWithSameExercise }
    }

    private func secondExercise(for muscle: MuscleGroup, on day: Day) -> Exercise? {
        let free = (choices[muscle] ?? []).filter { choice in !day.exercises.contains { $0.id == choice.exercise.id } }
        return free.preferring { !isUsedUp($0) }.preferring { !request.avoided.contains($0.exercise.id) }.first?.exercise
    }

    private func isUsedUp(_ choice: ExerciseOption) -> Bool {
        timesUsed[choice.exercise.id, default: 0] >= PlanConstants.workoutsPerWeekWithSameExercise
    }
}

/// What a week needs, whatever the model prefers. Our own judgement, not from a study.
private enum WeekBalance {
    /// The first exercise for the legs or the chest works several joints.
    static func opens(_ day: [Exercise], with exercise: Exercise) -> Bool {
        guard exercise.muscle == .quads || exercise.muscle == .chest, !day.contains(where: { $0.muscle == exercise.muscle }) else {
            return true
        }
        return exercise.pattern.movement == .compound
    }

    /// The back of the leg bends the knee one time and stretches the hip the next. Back, arms and core do not repeat a movement.
    static func takesTurns(_ choice: ExerciseOption, after last: ExerciseOption) -> Bool {
        switch choice.exercise.muscle {
        case .posteriorChain:
            last.exercise.pattern == .kneeFlexion
                ? choice.exercise.pattern == .hinge || choice.exercise.pattern == .hipThrust : choice.exercise.pattern == .kneeFlexion
        case .back, .arms, .core: choice.movement != last.movement
        case .quads, .chest, .shoulders, .calves, .adductors: true
        }
    }
}

private extension [ExerciseOption] {
    /// Only these where there are any, otherwise all.
    func preferring(_ isBetter: (ExerciseOption) -> Bool) -> Self {
        let better = filter(isBetter)
        return better.isEmpty ? self : better
    }
}
