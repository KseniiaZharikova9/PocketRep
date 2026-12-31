import Foundation
import Testing
@testable import PocketRep

extension OneAtATime {
    /// Rules that hold for all cases, and one test for each problem found in them, with the numbers it was found in.
    @MainActor
    struct AdjustCaseTests {
        private typealias Case = AdjustCases.Case
        private typealias ReportedWorkout = AdjustCases.ReportedWorkout
        private let catalog: ExerciseCatalog
        private let scheme: SetScheme

        init() throws { (catalog, scheme) = (try .test(), try .test()) }

        private func cases(_ ids: [Int]) async throws -> [Case] {
            let all = try await AdjustCases.all.value
            return try ids.map { id in try #require(all.first { $0.id == id }) }
        }

        /// Nothing about an exercise is harder: no more sets or weight, no more repetitions with the same weight, no less help, no shorter rest unless time is the reason.
        private func expectNotHarder(_ item: Case, than before: ReportedWorkout?, _ after: ReportedWorkout?) {
            guard let before, let after else { return }
            #expect(after.sets <= before.sets && after.minutes <= before.minutes, "\(item.id)")
            for new in after.exercises {
                guard let old = before.exercises.first(where: { $0.exercise == new.exercise }) else {
                    Issue.record("\(item.id) new \(new.exercise)"); continue
                }
                let isLighter = new.weightKg != nil && new.weightKg != old.weightKg
                // The scheme gives lighter sets as many repetitions as the first one has.
                let most = max(old.target ?? 0, isLighter ? scheme.easierReps[0] : 0)
                #expect(new.sets == old.sets && new.target ?? 0 <= most, "\(item.id) \(new.exercise)")
                if let weight = new.weightKg, let last = old.weightKg {
                    #expect(
                        catalog[new.exercise]?.load == .assistance ? weight >= last : weight <= last,
                        "\(item.id) \(new.exercise) \(last) \(weight)")
                }
                #expect(item.option.hasPrefix("time") || new.restSeconds == old.restSeconds, "\(item.id)")
            }
        }

        private func sets(_ muscle: MuscleGroup, _ schedule: AdjustCases.Plan?) -> Int {
            schedule?.days.flatMap(\.exercises).filter { catalog[$0.exercise]?.muscle == muscle }.map(\.sets).reduce(0, +) ?? 0
        }

        private func count(_ schedule: AdjustCases.Plan?) -> Int { schedule?.days.flatMap(\.exercises).count ?? 0 }

        // MARK: All cases

        @Test func nothingGetsHarderWhenSomethingEasierIsAsked() async throws {
            let easing = try await AdjustCases.all.value.filter {
                $0.option.hasPrefix("time") || $0.option.hasPrefix("sore") || ["tired", "better-now", "too-hard"].contains($0.option)
            }
            #expect(easing.count == 160)
            // A new time limit replaces an older one, so it is compared with the full workout.
            for item in easing {
                expectNotHarder(
                    item, than: item.option.hasPrefix("time") ? item.sessionWithoutLimit : item.sessionBefore, item.sessionAfter)
            }
        }

        @Test func everyAnswerDoesSomethingOrSaysWhyNot() async throws {
            let all = try await AdjustCases.all.value
            #expect(all.count == 350)
            for item in all {
                if let schedule = item.planAfter {
                    #expect(schedule != item.planBefore || item.sessionAfter != item.sessionBefore, "\(item.id) \(item.choice)")
                } else {
                    #expect(!item.reasons.isEmpty, "\(item.id) \(item.choice)")
                }
                if ["focus", "days", "split"].contains(item.option) || item.option.hasPrefix("hurts") {
                    #expect(!item.reasons.isEmpty, "\(item.id)")
                }
            }
        }

        @Test func protectedAreasAreKept() async throws {
            for item in try await AdjustCases.all.value {
                guard let schedule = item.planAfter else { continue }
                let areas = Set(schedule.protected.compactMap(Limitation.init))
                for exercise in schedule.days.flatMap(\.exercises).compactMap({ catalog[$0.exercise] }) {
                    #expect(
                        exercise.avoidFor.isDisjoint(with: areas) || (item.option == "swap" && exercise.isChoice(for: areas)),
                        "\(item.id) \(exercise.id)")
                }
            }
        }

        // MARK: Found problems

        @Test func soreMusclesDoNotEndTheEasierWeek() async throws {
            for item in try await cases([76, 77, 97]) { expectNotHarder(item, than: item.sessionBefore, item.sessionAfter) }
            let first = try #require(try await cases([76]).first)
            #expect(first.planAfter == nil && first.reasonIDs.first?.hasPrefix("trainedLater") == true)
        }

        @Test func moreForAMuscleIsMoreOrIsExplained() async throws {
            let all = try await AdjustCases.all.value.filter { $0.option == "focus" }
            #expect(Set([301, 304, 307, 308, 309, 310, 316, 317, 318, 319]).isSubset(of: all.map(\.id)))
            for item in all {
                guard let muscle = MuscleGroup(rawValue: item.choice.replacing("focus ", with: "")), let after = item.planAfter else {
                    continue
                }
                #expect(
                    sets(muscle, after) > sets(muscle, item.planBefore)
                        && sets(muscle, after) <= PlanConstants.allowedSetsPerMusclePerWeek.upperBound, "\(item.id)")
                #expect(after.days.allSatisfy { $0.minutes <= PlanConstants.longestWorkoutWithWalksInMinutes }, "\(item.id)")
                // One exercise more on one day, and nothing else.
                let added = zip(after.days, item.planBefore?.days ?? []).flatMap { new, old in
                    new.exercises.filter { exercise in !old.exercises.contains { $0.exercise == exercise.exercise } }
                }
                #expect(
                    added.count == 1 && catalog[added[0].exercise]?.muscle == muscle && added[0].sets == scheme.workingSets, "\(item.id)")
                // A day that gets too long gives up its last small exercise for it.
                let left = zip(item.planBefore?.days ?? [], after.days).flatMap { old, new in
                    old.exercises.filter { exercise in !new.exercises.contains { $0.exercise == exercise.exercise } }
                }
                #expect(count(after) == count(item.planBefore) + 1 - left.count && left.count <= 1, "\(item.id)")
                #expect(
                    left.allSatisfy {
                        catalog[$0.exercise]?.muscle.isSmall == true || scheme.isSmall($0.exercise) || catalog[$0.exercise]?.muscle == .core
                    }, "\(item.id)")
            }
        }

        @Test func aShorterWorkoutFits() async throws {
            for item in try await AdjustCases.all.value {
                guard item.option.hasPrefix("time"), let after = item.sessionAfter, let limit = Int(item.option.dropFirst("time-".count))
                else {
                    continue
                }
                #expect(after.minutes <= limit && after.exercises.count > 1 && after.exercises[0].sets > 0, "\(item.id) \(after.minutes)")
                #expect(after.exercises.allSatisfy { $0.restSeconds >= 60 }, "\(item.id)")
            }
            #expect(Set(try await cases([2, 3, 9, 12, 13, 18]).map(\.option)) == ["time-20"])
        }

        @Test func tooEasyStaysWithinThePlan() async throws {
            for item in try await AdjustCases.all.value where item.option == "too-easy" {
                for new in item.sessionAfter?.exercises ?? [] {
                    let old = item.sessionBefore?.exercises.first { $0.exercise == new.exercise }?.target ?? 0
                    #expect(new.target ?? 0 <= max(new.to, old, scheme.mostReps(of: new.exercise)), "\(item.id) \(new.exercise)")
                }
            }
            // Nothing recorded for the next workout, an easy workout on purpose, and the easier week.
            #expect(try await cases([222, 230, 237]).map(\.reasonIDs) == [["firstSetTells"], ["easyOnPurpose"], ["easyOnPurpose"]])
        }

        @Test func tooHardWithoutAnyWeightStillHelps() async throws {
            for item in try await cases([242, 250, 257]) {
                #expect(item.sessionAfter != nil && item.sessionAfter != item.sessionBefore, "\(item.id)")
                expectNotHarder(item, than: item.sessionBefore, item.sessionAfter)
            }
        }

        @Test func painChangesOnlyWhatLoadsTheArea() async throws {
            for item in try await AdjustCases.all.value where item.option.hasPrefix("hurts") {
                guard let before = item.planBefore, let after = item.planAfter,
                    let area = Limitation(rawValue: String(item.option.dropFirst("hurts-".count)))
                else { continue }
                for (old, new) in zip(before.days, after.days) {
                    for kept in old.exercises where catalog[kept.exercise]?.avoidFor.contains(area) == false {
                        #expect(
                            new.exercises.contains { $0.exercise == kept.exercise && $0.sets == kept.sets }, "\(item.id) \(kept.exercise)")
                    }
                    // The workout does not shrink, unless the back of the leg has no room to stand in for the front.
                    let isFull = sets(.posteriorChain, after) + scheme.workingSets > PlanConstants.allowedSetsPerMusclePerWeek.upperBound
                    #expect(
                        new.exercises.count == old.exercises.count || (isFull && new.exercises.count == old.exercises.count - 1),
                        "\(item.id) \(old.sets) \(new.sets)")
                }
            }
        }

        @Test func aProtectedKneeSaysThatTheThighsGetLess() async throws {
            for item in try await cases([163, 165, 166, 167, 168, 171, 172, 174, 176]) {
                #expect(sets(.quads, item.planAfter) >= PlanConstants.allowedSetsPerMusclePerWeek.lowerBound, "\(item.id)")
                #expect(
                    (sets(.quads, item.planAfter) < sets(.quads, item.planBefore)) == item.reasonIDs.contains("thighsGetLess"), "\(item.id)"
                )
                #expect(sets(.posteriorChain, item.planAfter) <= PlanConstants.allowedSetsPerMusclePerWeek.upperBound, "\(item.id)")
            }
        }

        @Test func aProtectedShoulderGetsVariety() async throws {
            for item in try await AdjustCases.all.value where item.option == "hurts-shoulder" {
                let days = item.planAfter?.days.map { Set($0.exercises.map(\.exercise)) } ?? []
                #expect(days.count { $0.contains("machine-chest-press") } <= PlanConstants.workoutsPerWeekWithSameExercise, "\(item.id)")
            }
        }

        @Test func everyReasonIsListed() async throws {
            for item in try await cases([10, 16, 17, 30, 31, 37, 51]) {
                guard let after = item.sessionAfter, let full = item.sessionWithoutLimit else { continue }
                #expect(after.reasons.count == full.reasons.count + (after.minutes < full.minutes ? 1 : 0), "\(item.id) \(after.reasons)")
                #expect(!after.reasons.contains { $0.contains("Shorter") }, "\(item.id)")
            }
        }

        @Test func smallDumbbellsKeepTheirWeight() async throws {
            for item in try await cases([65, 68, 86, 93, 146]) {
                for new in item.sessionAfter?.exercises ?? [] {
                    guard let load = catalog[new.exercise]?.load, load == .dumbbells || load == .singleDumbbell, let weight = new.weightKg,
                        let old = item.sessionBefore?.exercises.first(where: { $0.exercise == new.exercise }), let last = old.weightKg
                    else { continue }
                    #expect(weight >= last * (1 - scheme.steps.largestDown), "\(item.id) \(new.exercise) \(last) \(weight)")
                    let area = BodyArea(rawValue: item.option.replacing("sore-", with: "")),
                        muscle = try #require(catalog[new.exercise]).muscle
                    guard area?.muscles.contains(muscle) != false else { continue }
                    #expect((weight, new.target, new.sets) != (last, old.target, old.sets), "\(item.id) \(new.exercise)")
                }
            }
            let steps = WeightSteps(.dumbbells)
            #expect(steps.eased(2, share: 0.9) == 2 && steps.eased(20, share: 0.9) == 18)
        }

        @Test func aSwapStaysWithTheSameMuscle() async throws {
            let swaps = try await AdjustCases.all.value.filter { $0.option.hasPrefix("swap") }
            // As they were offered in cases 278 and 298, 296, 299, 275 and 295.
            for (old, new) in [
                ("seated-leg-curl", "hip-abduction-machine"), ("biceps-curl-machine", "triceps-pushdown"),
                ("chest-supported-row", "bird-dog"), ("hip-abduction-machine", "barbell-rdl"),
            ] {
                #expect(try #require(catalog[old]).mainMuscle != (try #require(catalog[new]).mainMuscle), "\(old) \(new)")
            }
            #expect(!swaps.contains { $0.reasonIDs.contains("notPossible") })
            for item in swaps where item.choice.hasPrefix("swap") {
                let ids = item.choice.replacing("swap ", with: "").components(separatedBy: " -> ")
                #expect(catalog[ids[0]]?.mainMuscle == catalog[ids[1]]?.mainMuscle, "\(item.id) \(item.choice)")
            }
        }

        // MARK: The second check

        /// "At least twice a week" is said only where it is true. Otherwise the muscles are named.
        @Test func theWeekIsDescribedAsItIs() async throws {
            let text = CatalogText.app(.english), any = CatalogText.anyText
            let twice = try text(.changeMusclesTwice), once = try text.opening(of: .changeMusclesOnce(muscles: any)),
                never = try text.opening(of: .changeMusclesNever(muscles: any))
            for item in try await AdjustCases.all.value where item.option == "days" || item.option == "split" {
                let schedule = try #require(item.planAfter)
                let counts = CoveredMuscle.allCases.map { muscle in
                    schedule.days.count { $0.exercises.contains { catalog[$0.exercise]?.covers.contains(muscle) == true } }
                }
                #expect(item.reasons.contains(twice) == counts.allSatisfy { $0 >= 2 }, "\(item.id)")
                #expect(
                    item.reasons.contains { $0.hasPrefix(once) } == counts.contains(1)
                        && item.reasons.contains { $0.hasPrefix(never) } == counts.contains(0), "\(item.id)")
            }
            let hamstrings = try text(.changeMusclesNever(muscles: text(CoveredMuscle.hamstrings.title)))
            for item in try await cases([339, 349]) { #expect(item.reasons.contains(hamstrings), "\(item.id)") }
        }

        @Test func lessAndMoreWorkAreNamed() async throws {
            let text = CatalogText.app(.english), any = CatalogText.anyNumber
            func starts(_ reason: String, _ texts: LocalizedStringResource...) throws -> Bool {
                try texts.contains { try reason.hasPrefix(text.opening(of: $0)) }
            }
            func total(_ schedule: AdjustCases.Plan?) -> Int { schedule?.days.map(\.sets).reduce(0, +) ?? 0 }
            for item in try await AdjustCases.all.value where item.option == "days" || item.option == "split" {
                let change = Double(total(item.planAfter)) / Double(total(item.planBefore)) - 1, reason = item.reasons[0]
                #expect(
                    try starts(reason, .changeFewerDaysLess(before: any, after: any), .changeLessWork(before: any, after: any))
                        == (change < -0.05), "\(item.id) \(reason)")
                #expect(
                    try starts(reason, .changeMoreDaysMore(before: any, after: any), .changeMoreWork(before: any, after: any))
                        == (change > 0.05), "\(item.id) \(reason)")
                #expect(try starts(reason, .changeWhyDays, .changeWhySplit) == (abs(change) <= 0.05), "\(item.id) \(reason)")
            }
            for item in try await cases([327, 333, 336]) {
                #expect(try starts(item.reasons[0], .changeFewerDaysLess(before: any, after: any)), "\(item.id)")
            }
        }

        @Test func theTotalIsSaidOnce() throws {
            let rules = try TrainingRules.test(), profile = UserProfile(experience: .intermediate, daysPerWeek: 5)
            let before = TrainingPlan(profile: profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
            let changes = [PlanChange.days(2), .split(.fullBody)]
            let after = try #require(TrainingPlanEditor(rules: rules).changing(changes, in: before, history: [], on: .now))
            #expect(changes.compactMap { $0.reason(from: before, to: after, catalog: catalog) }.count == 1)
        }

        /// About 20 % less, by a step the equipment has.
        @Test func afterAnIllnessTheNearestStepCounts() async throws {
            func after(_ load: LoadType, _ weight: Double, step: Double? = nil) -> Double {
                WeightSteps(load, step: step).easedToNearest(weight, share: 0.8)
            }
            #expect(after(.stack, 30) == 25 && after(.cable, 15) == 12.5 && after(.dumbbells, 6) == 5)
            // Nothing lighter to lift: the weight stays, and the repetitions go down.
            #expect(after(.dumbbells, 2) == 2 && after(.stack, 5) == 5 && after(.stack, 15) == 10)
            #expect(after(.stack, 15, step: 2.5) == 12.5 && after(.assistance, 25) > 25)
            for load in LoadType.allCases where load != .assistance && load != .bodyweight {
                let step = load.rules.stepKg
                for weight in stride(from: step * 5, through: 150, by: step) where weight > load.rules.lightestKg ?? 0 {
                    let lighter = after(load, weight)
                    let steps = WeightSteps(load), size = steps.size(at: weight)
                    #expect(
                        lighter < weight && abs(lighter - weight * 0.8) <= size / 2 + 0.001 && steps.nearest(lighter) == lighter,
                        "\(load) \(weight) \(lighter)")
                }
            }
            // Other reasons still round down.
            #expect(WeightSteps(.stack).eased(30, share: 0.8) == 20)
            for item in try await AdjustCases.all.value where item.option == "better-now" {
                expectNotHarder(item, than: item.sessionBefore, item.sessionAfter)
            }
        }

        @Test func thirtyMinutesKeepThreeExercisesAndAPull() async throws {
            for item in try await cases([31, 33]) {
                let workout = try #require(item.sessionAfter)
                #expect(
                    workout.exercises.count == 3 && workout.exercises.allSatisfy { $0.sets == scheme.workingSets } && workout.minutes <= 30,
                    "\(item.id)")
            }
            for item in try await AdjustCases.all.value where item.option.hasPrefix("time") {
                guard let full = item.sessionWithoutLimit, let short = item.sessionAfter else { continue }
                // Two exercises are the legs and, in turns, a push or a pull.
                guard short.exercises.count > 2 else { continue }
                func pulls(_ workout: ReportedWorkout) -> Bool {
                    workout.exercises.contains { catalog[$0.exercise]?.movementGroup == .pull }
                }
                #expect(!pulls(full) || pulls(short), "\(item.id)")
            }
        }

        // MARK: Knee

        @Test func theLegPressIsOnlyAChoice() async throws {
            let rules = try TrainingRules.test(), editor = TrainingPlanEditor(rules: rules)
            let profile = UserProfile(experience: .intermediate, limitations: [.knee])
            let plan = TrainingPlan(profile: profile, schedule: try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
            let day = try #require(plan.schedule.days.first { $0.exercises.contains { $0.exerciseID == "wall-sit" } })
            #expect(!plan.schedule.days.flatMap(\.exercises).contains { $0.exerciseID == "leg-press" })
            let options = editor.alternatives(to: "wall-sit", onDay: day.id, in: plan, history: [], hurts: false)
            #expect(options.map(\.id) == ["leg-press"] && options.allSatisfy(\.needsConfirmation))
            #expect(editor.alternatives(to: "wall-sit", onDay: day.id, in: plan, history: [], hurts: true).isEmpty)
            let chosen = try #require(editor.changing([.replace("wall-sit", with: "leg-press")], in: plan, history: [], on: .now))
            #expect(
                chosen.schedule.days.flatMap(\.exercises).contains { $0.exerciseID == "leg-press" }
                    && editor.undoing(in: chosen).confirmed.isEmpty)
            for id in ["leg-press", "wall-sit"] {
                let exercise = try #require(catalog[id])
                #expect(exercise.cue(for: [.knee])?.key == exercise.careText.key && exercise.cue(for: [])?.key == exercise.cue?.key)
                #expect(!exercise.steps(for: [.knee]).contains { $0.string(in: Locale(identifier: "en")).contains("90") })
            }
            // It gets more repetitions, not more weight.
            #expect(
                try #require(catalog["leg-press"]).adapted(to: [.knee]).isLightOnly
                    && !(try #require(catalog["leg-press"]).adapted(to: []).isLightOnly))
        }

        @Test(.enabled(if: ProcessInfo.processInfo.environment["CASES_DIR"] != nil))
        func write() async throws {
            let folder = URL(filePath: try #require(ProcessInfo.processInfo.environment["CASES_DIR"]))
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
            try encoder.encode(try await AdjustCases.all.value).write(
                to: folder.appending(path: "adjust-cases.json"), options: .withoutOverwriting)
        }
    }
}
