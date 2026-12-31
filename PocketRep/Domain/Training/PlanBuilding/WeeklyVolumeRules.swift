/// Changes to a planned week that touch only the exercises they are about.
struct WeeklyVolumeRules: Sendable {
    private let setsPerExercise: Int
    private let mostExercisesOfBeginners: Int

    private let rules: TrainingRules
    private let prescriber: SetsAndRepsRules

    init(rules: TrainingRules) {
        self.rules = rules
        prescriber = SetsAndRepsRules(rules: rules)
        setsPerExercise = rules.scheme.workingSets
        mostExercisesOfBeginners = rules.scheme.mostExercisesOfBeginners
    }

    /// One exercise more for the muscle, on the shortest day that trains it, as far as the week and the workouts have room.
    /// Beginners get it after their first weeks. Until then the muscle comes earlier in the workout.
    func emphasizing(
        _ muscle: MuscleGroup, in schedule: WeekSchedule, profile: UserProfile, wishes: PlanWishes, confirmed: Set<Exercise.ID>, stage: Int
    ) -> WeekSchedule {
        let sorted = WeekSchedule(days: schedule.days.map { $0.with(rules.order.sorted($0.exercises, first: muscle)) })
        guard !prescriber.isStarting(profile, stage: stage), extra(for: muscle, in: schedule, profile: profile).isEmpty,
            schedule.weeklySets(for: muscle, in: rules.catalog) + setsPerExercise <= PlanConstants.allowedSetsPerMusclePerWeek.upperBound
        else { return sorted }
        let used = Dictionary(grouping: schedule.days.flatMap(\.exercises).map(\.exerciseID)) { $0 }.mapValues(\.count)
        let choices = rules.selector.candidates(for: muscle, profile: profile, confirmed: confirmed).filter {
            !wishes.leftOut.contains($0.id)
        }
        let days = sorted.days.filter { day in day.exercises.contains { rules.catalog[$0.exerciseID]?.muscle == muscle } }
        for day in days.sorted(by: { ($0.estimatedMinutes, $0.id) < ($1.estimatedMinutes, $1.id) }) {
            let free = choices.filter { choice in !day.exercises.contains { $0.exerciseID == choice.id } }
            guard
                let new = free.first(where: { used[$0.id, default: 0] == 0 })
                    ?? free.first(where: { used[$0.id, default: 0] < PlanConstants.workoutsPerWeekWithSameExercise })
            else { continue }
            let longer = day.with(rules.order.sorted(day.exercises + [prescribed(new, profile)], first: muscle))
            guard longer.fits(minutes: PlanConstants.longestWorkoutWithoutWalksInMinutes) else { continue }
            let schedule = withinTime(
                WeekSchedule(days: sorted.days.map { $0.id == day.id ? longer : $0 }), profile: profile, emphasis: muscle)
            guard schedule.days.allSatisfy({ $0.id != day.id || isInTime($0, profile) }) else { continue }
            return schedule
        }
        return withinTime(sorted, profile: profile, emphasis: muscle)
    }

    /// Takes the extra exercise back.
    func withoutEmphasis(on muscle: MuscleGroup, in schedule: WeekSchedule, profile: UserProfile) -> WeekSchedule {
        let extra = extra(for: muscle, in: schedule, profile: profile)
        return withinTime(
            WeekSchedule(
                days: schedule.days.map { day in day.with(rules.order.sorted(day.exercises.filter { extra[day.id] != $0.exerciseID })) }),
            profile: profile, emphasis: nil)
    }

    // MARK: Time

    /// A day that is too long with its walks loses its last small exercise. What was left out before comes back first, in case there is time again.
    func withinTime(_ schedule: WeekSchedule, profile: UserProfile, emphasis: MuscleGroup?) -> WeekSchedule {
        var days = schedule.days.map { day in
            let back = (day.leftOutForTime ?? []).filter { left in !day.exercises.contains { $0.exerciseID == left.exerciseID } }
            var full = back.isEmpty ? day : day.with(rules.order.sorted(day.exercises + back, first: emphasis))
            full.leftOutForTime = nil
            return full
        }
        for index in days.indices {
            while !isInTime(days[index], profile), let id = lastSmall(on: index, in: days, emphasis: emphasis) {
                let left = days[index].exercises.filter { $0.exerciseID == id }
                days[index] = days[index].with(days[index].exercises.filter { $0.exerciseID != id })
                days[index].leftOutForTime = (days[index].leftOutForTime ?? []) + left
            }
        }
        return WeekSchedule(days: days)
    }

    private func isInTime(_ day: TrainingDay, _ profile: UserProfile) -> Bool {
        var day = day
        day.walks = rules.walks?.usual(for: profile)
        return day.fits(minutes: PlanConstants.longestWorkoutWithWalksInMinutes)
    }

    /// Small muscles go first, then small movements the rest of the week makes up for. The focus of the user stays.
    private func lastSmall(on index: Int, in days: [TrainingDay], emphasis: MuscleGroup?) -> Exercise.ID? {
        let exercises = days[index].exercises.compactMap { rules.catalog[$0.exerciseID] }.filter { $0.muscle != emphasis }
        if let small = exercises.last(where: \.muscle.isSmall) { return small.id }
        return exercises.last { exercise in
            guard rules.scheme.isSmall(exercise.id) || exercise.muscle == .core else { return false }
            var rest = days
            rest[index] = rest[index].with(rest[index].exercises.filter { $0.exerciseID != exercise.id })
            let week = WeekSchedule(days: rest)
            return week.weeklySets(for: exercise.muscle, in: rules.catalog) >= PlanConstants.allowedSetsPerMusclePerWeek.lowerBound
                && week.weeklyWorkouts(for: exercise.muscle, in: rules.catalog) >= PlanConstants.timesPerWeekEachMuscleShouldBeTrained
        }?.id
    }

    /// What a day has for the muscle beyond the usual week. The last one of the day.
    private func extra(for muscle: MuscleGroup, in schedule: WeekSchedule, profile: UserProfile) -> [TrainingDay.ID: Exercise.ID] {
        let usual = WeekTemplate(for: profile, mostExercisesOfBeginners: mostExercisesOfBeginners).days
        guard usual.count == schedule.days.count else { return [:] }
        return Dictionary(
            uniqueKeysWithValues: zip(schedule.days, usual).compactMap { day, usual in
                func present(_ muscle: MuscleGroup) -> [Exercise.ID] {
                    day.exercises.map(\.exerciseID).filter { rules.catalog[$0]?.muscle == muscle }
                }
                func planned(_ muscle: MuscleGroup) -> Int { usual.muscles.count { $0 == muscle } }
                // The back of the leg stands in where the knees leave nothing for the front.
                let standIns = muscle == .posteriorChain ? max(planned(.quads) - present(.quads).count, 0) : 0
                let own = present(muscle)
                return own.count > planned(muscle) + standIns ? own.last.map { (day.id, $0) } : nil
            })
    }

    /// Every exercise has the sets of today's rules. Where that is too much for a week, or for a beginner's workout, an exercise goes.
    func withCurrentSets(_ schedule: WeekSchedule, profile: UserProfile, wishes: PlanWishes) -> WeekSchedule {
        let usual = WeekTemplate(for: profile, mostExercisesOfBeginners: mostExercisesOfBeginners).days
        var days = schedule.days.map { day in
            day.with(
                day.exercises.map { old in
                    var item = old
                    item.sets = setsPerExercise
                    return item
                })
        }
        if usual.count == days.count {
            for index in days.indices { days[index] = withCalves(days[index], as: usual[index], days, profile, wishes) }
        }
        if profile.experience == .beginner, usual.count == days.count {
            for index in days.indices {
                var needed = usual[index].muscles, items = days[index].exercises, surplus: [Exercise.ID] = []
                for item in items {
                    if let place = rules.catalog[item.exerciseID].flatMap({ needed.firstIndex(of: $0.muscle) }) {
                        needed.remove(at: place)
                    } else {
                        surplus.append(item.exerciseID)
                    }
                }
                while items.count > max(mostExercisesOfBeginners, usual[index].muscles.count), let id = surplus.popLast() {
                    items.removeAll { $0.exerciseID == id }
                }
                days[index] = days[index].with(items)
            }
        }
        for muscle in MuscleGroup.allCases {
            while WeekSchedule(days: days).weeklySets(for: muscle, in: rules.catalog)
                > PlanConstants.allowedSetsPerMusclePerWeek.upperBound,
                let index = days.lastIndex(where: { $0.exercises.count { rules.catalog[$0.exerciseID]?.muscle == muscle } > 1 }),
                let id = days[index].exercises.last(where: { rules.catalog[$0.exerciseID]?.muscle == muscle })?.exerciseID
            {
                days[index] = days[index].with(days[index].exercises.filter { $0.exerciseID != id })
            }
        }
        return withinTime(WeekSchedule(days: days), profile: profile, emphasis: wishes.emphasis)
    }

    /// The second leg day had a machine for the inner thigh where it has a calf raise now. The user's own choice stays.
    private func withCalves(
        _ day: TrainingDay, as usual: WeekTemplate.Day, _ days: [TrainingDay], _ profile: UserProfile, _ wishes: PlanWishes
    ) -> TrainingDay {
        func has(_ muscle: MuscleGroup) -> Bool { day.exercises.contains { rules.catalog[$0.exerciseID]?.muscle == muscle } }
        guard usual.muscles.contains(.calves), !has(.calves), wishes.emphasis != .adductors,
            let old = day.exercises.last(where: {
                rules.catalog[$0.exerciseID]?.muscle == .adductors && !wishes.included.contains($0.exerciseID)
            })
        else { return day }
        let used = Set(days.flatMap(\.exercises).map(\.exerciseID))
        let options = rules.selector.candidates(for: .calves, profile: profile).filter { !wishes.leftOut.contains($0.id) }
        guard let new = options.first(where: { !used.contains($0.id) }) ?? options.first else { return day }
        return day.with(
            rules.order.sorted(
                day.exercises.map { $0.exerciseID == old.exerciseID ? prescribed(new, profile) : $0 }, first: wishes.emphasis))
    }

    /// Only exercises that load the area are replaced. Nil when a main muscle would be left without any.
    /// - Parameter profile: protects the area already.
    func protecting(_ area: Limitation, in schedule: WeekSchedule, profile: UserProfile, wishes: PlanWishes, confirmed: Set<Exercise.ID>)
        -> WeekSchedule?
    {
        func isAffected(_ id: Exercise.ID) -> Bool { rules.catalog[id]?.avoidFor.contains(area) ?? false }
        var used = Dictionary(grouping: schedule.days.flatMap(\.exercises).map(\.exerciseID).filter { !isAffected($0) }) { $0 }.mapValues(
            \.count)
        var gaps: [TrainingDay.ID] = []
        var days: [TrainingDay] = []
        for var day in schedule.days {
            day.leftOutForTime = day.leftOutForTime?.filter { !isAffected($0.exerciseID) }
            guard day.exercises.contains(where: { isAffected($0.exerciseID) }) else { days.append(day); continue }
            var items: [PlannedExercise] = []
            var taken = Set(day.exercises.map(\.exerciseID).filter { !isAffected($0) })
            for item in day.exercises {
                guard isAffected(item.exerciseID), let old = rules.catalog[item.exerciseID] else { items.append(item); continue }
                let options = rules.selector.candidates(for: old.muscle, profile: profile, confirmed: confirmed).filter {
                    !taken.contains($0.id)
                }
                let liked = options.filter { !wishes.leftOut.contains($0.id) }
                if let new = (liked.isEmpty ? options : liked).enumerated().min(by: {
                    rank($0, old, used).lexicographicallyPrecedes(rank($1, old, used))
                })?.element {
                    items.append(prescribed(new, profile))
                    taken.insert(new.id)
                    used[new.id, default: 0] += 1
                } else if old.muscle == .quads {
                    gaps.append(day.id)
                }
            }
            let muscles = Set(items.compactMap { rules.catalog[$0.exerciseID]?.muscle })
            let lost = Set(day.exercises.compactMap { rules.catalog[$0.exerciseID]?.muscle }).subtracting(muscles)
            guard lost.allSatisfy(\.isSmall) else { return nil }
            days.append(day.with(rules.order.sorted(items, first: wishes.emphasis)))
        }
        return withinTime(
            filling(gaps, in: WeekSchedule(days: days), profile: profile, wishes: wishes, confirmed: confirmed), profile: profile,
            emphasis: wishes.emphasis)
    }

    /// The knees can leave no second exercise for the front of the thigh. Then the back of the leg and the hips get the time.
    func filling(_ gaps: [TrainingDay.ID], in schedule: WeekSchedule, profile: UserProfile, wishes: PlanWishes, confirmed: Set<Exercise.ID>)
        -> WeekSchedule
    {
        var schedule = schedule
        for gap in gaps {
            guard let day = schedule.days.first(where: { $0.id == gap }) else { continue }
            let present = day.exercises.compactMap { rules.catalog[$0.exerciseID] }
            let used = Dictionary(grouping: schedule.days.flatMap(\.exercises).map(\.exerciseID)) { $0 }.mapValues(\.count)
            let room = PlanConstants.allowedSetsPerMusclePerWeek.upperBound - schedule.weeklySets(for: .posteriorChain, in: rules.catalog)
            let options = rules.selector.candidates(for: .posteriorChain, profile: profile, confirmed: confirmed)
                .filter { option in !wishes.leftOut.contains(option.id) && !present.contains { $0.id == option.id } }
            // A movement the day does not have yet comes first.
            let best = options.enumerated().min { lhs, rhs in
                func rank(_ option: (offset: Int, element: Exercise)) -> [Int] {
                    [
                        present.contains { $0.pattern == option.element.pattern } ? 1 : 0, option.element.role == .main ? 0 : 1,
                        used[option.element.id, default: 0], option.offset,
                    ]
                }
                return rank(lhs).lexicographicallyPrecedes(rank(rhs))
            }?.element
            guard let best, room >= setsPerExercise else { continue }
            let item = prescribed(best, profile)
            schedule = WeekSchedule(
                days: schedule.days.map {
                    $0.id == gap ? $0.with(rules.order.sorted($0.exercises + [item], first: wishes.emphasis)) : $0
                })
        }
        return schedule
    }

    /// Not too often in the week, then the same main muscle, then the usual order.
    private func rank(_ option: (offset: Int, element: Exercise), _ old: Exercise, _ used: [Exercise.ID: Int]) -> [Int] {
        let count = used[option.element.id, default: 0]
        return [
            count >= PlanConstants.workoutsPerWeekWithSameExercise ? 1 : 0, option.element.mainMuscle == old.mainMuscle ? 0 : 1,
            option.element.role == .main ? 0 : 1, count, option.offset,
        ]
    }

    private func prescribed(_ exercise: Exercise, _ profile: UserProfile) -> PlannedExercise {
        prescriber.prescribe(exercise, profile: profile)
    }
}
