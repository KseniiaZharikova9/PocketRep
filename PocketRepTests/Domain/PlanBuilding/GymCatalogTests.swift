import Foundation
import Testing
@testable import PocketRep

struct GymCatalogTests {
    private let rules: TrainingRules
    init() throws { rules = try .test() }

    @Test func theCatalogIsComplete() {
        let all = rules.catalog.exercises
        #expect(all.count == 64 && Set(all.map(\.id)).count == 64)
        #expect(
            rules.catalog.archivedIDs == ["sit-to-stand", "dumbbell-floor-press", "prone-w-squeeze", "reverse-snow-angel", "pike-push-up"])
        for exercise in all {
            if let bar = exercise.barVersion { #expect(rules.catalog[bar]?.load == .barbell) }
        }
        for exercise in all {
            print(
                "CATALOG|\(exercise.id)|\(exercise.muscle)|\(exercise.equipment)|\(exercise.load)|\(exercise.pattern)|\(exercise.pattern.movement)|\(exercise.role)|\(exercise.level)|\(exercise.avoidFor.map(\.rawValue).sorted().joined(separator: "+"))|\(exercise.hasClip)"
            )
        }
    }

    /// Retired and secondary exercises, and anything only for the experienced, stay out of a default plan.
    @Test func plansUseTheGymAndSecondaryExercisesOnlyFillGaps() throws {
        let planBuilder = TrainingPlanBuilder(rules: rules)
        var gaps: Set<String> = []
        for profile in TrainingPlanBuilderTests.profiles {
            let schedule = try planBuilder.makeSchedule(for: profile)
            for day in schedule.days {
                #expect(day.exercises.count <= 6)
                for item in day.exercises {
                    let exercise = try #require(rules.catalog[item.exerciseID])
                    #expect(
                        exercise.role != .archived && exercise.level <= profile.experience && !exercise.needsConfirmation
                            && !exercise.isLightOnly)
                    #expect(exercise.avoidFor.isDisjoint(with: profile.limitations))
                    if profile.experience == .beginner { #expect(exercise.load != .barbell) }
                    if exercise.role == .secondary {
                        #expect(!profile.limitations.isEmpty)
                        gaps.insert(
                            "\(profile.limitations.map(\.rawValue).sorted().joined(separator: "+")) \(profile.experience) \(exercise.muscle): \(exercise.id)"
                        )
                    }
                }
                // Small groups never replace a main one.
                let main = Set(
                    (day.exercises + (day.leftOutForTime ?? [])).compactMap { rules.catalog[$0.exerciseID]?.muscle }.filter { !$0.isSmall })
                #expect(
                    day.focus != .fullBody || main.count == MuscleGroup.main.count
                        || (profile.experience == .beginner && main.isSuperset(of: [.quads, .back])))
            }
            for muscle in MuscleGroup.main {
                #expect(
                    schedule.days.count { $0.exercises.contains { rules.catalog[$0.exerciseID]?.muscle == muscle } } >= 2
                        || !profile.limitations.isEmpty, "\(muscle)")
            }
        }
        for gap in gaps.sorted() { print("GAP|\(gap)") }
    }

    @Test func sessionsStartWithSeveralJointsAndEndWithTheCore() throws {
        for profile in TrainingPlanBuilderTests.profiles {
            for day in try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile).days {
                let patterns = day.exercises.compactMap { rules.catalog[$0.exerciseID]?.pattern }
                if let bridge = patterns.firstIndex(of: .hipThrust), let opening = patterns.firstIndex(of: .hipAbduction) {
                    #expect(opening < bridge)
                }
                let others = patterns.filter { $0 != .hipAbduction || !patterns.contains(.hipThrust) }.map(\.movement)
                #expect(others == others.sorted())
            }
        }
        let items = ["dead-bug", "leg-extension", "hip-thrust", "leg-press", "hip-abduction-machine"].map {
            PlannedExercise(exerciseID: $0, sets: 2, target: 8...12, restSeconds: 90, repsInReserve: 3)
        }
        #expect(
            rules.order.sorted(items).map(\.exerciseID) == [
                "hip-abduction-machine", "hip-thrust", "leg-press", "leg-extension", "dead-bug",
            ])
    }

    @Test func swapsOfferTheSameMovementFirst() throws {
        let plan = try TrainingPlan.sample()
        let day = try #require(plan.schedule.days.first)
        let options = TrainingPlanEditor(rules: rules).alternatives(to: "leg-press", onDay: day.id, in: plan, history: [], hurts: false)
        #expect(options.first?.exercise.pattern == .squat && options.contains { $0.id == "goblet-squat" })
        let back = try #require(day.exercises.first { rules.catalog[$0.exerciseID]?.muscle == .back })
        let experienced = try TrainingPlan.sample(UserProfile(experience: .intermediate))
        let pullUp = TrainingPlanEditor(rules: rules).alternatives(
            to: back.exerciseID, onDay: 1, in: experienced, history: [], hurts: false
        ).first { $0.id == "pull-up" }
        #expect(pullUp?.needsConfirmation == true)
        // Beginners can choose it too, but only after saying that they can.
        #expect(!rules.selector.isAllowed(try #require(rules.catalog["pull-up"]), for: UserProfile(experience: .advanced)))
        #expect(rules.selector.isAllowed(try #require(rules.catalog["pull-up"]), for: UserProfile(), confirmed: ["pull-up"]))
    }
}
