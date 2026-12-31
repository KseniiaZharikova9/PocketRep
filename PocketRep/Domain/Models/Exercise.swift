import Foundation

struct Exercise: Identifiable, Sendable {
    enum Role: String, Decodable, Sendable {
        case main
        /// For a protected area or the user's own choice. Planned only when no main exercise fits.
        case secondary
        /// From earlier versions. Old workouts still show it, but it is never planned.
        case archived
    }

    let id: String
    let muscle: MuscleGroup
    let pattern: MovementPattern
    let load: LoadType
    let role: Role
    let level: Experience
    let avoidFor: Set<Limitation>
    /// Held for time instead of counted in reps.
    let isTimed: Bool
    /// For `EmptyBarRules`. Nil without a bar.
    let barShare: Double?
    /// What the number leaves out, or how to read it.
    let loadNote: LoadNote?
    /// A bar over the chest or throat: needs safety pins or a second person.
    let needsSpotter: Bool
    /// Planned only after the user said it is possible.
    let needsConfirmation: Bool
    /// More reps instead of more weight.
    private(set) var isLightOnly: Bool
    /// False while there is no clip, or while the clip shows the movement wrong.
    let hasClip: Bool
    /// Nil for archived exercises.
    let technique: Technique?
    /// The barbell exercise with the same movement, if there is one.
    let barVersion: Exercise.ID?
    /// Where it is also in `avoidFor`, the exercise is never planned, only chosen by the user.
    let care: ExerciseCare?

    var equipment: Equipment { load.rules.equipment }
    var usesWeight: Bool { load != .bodyweight }
    var isLoadPerHand: Bool { load.rules.entry == .perHand }

    var mainMuscle: MainMuscle {
        switch muscle {
        case .quads: .quads
        case .chest: .chest
        case .shoulders: .shoulders
        case .core: .core
        case .calves: .calves
        case .adductors: .adductors
        case .back: pattern == .trunkStability ? .lowerBack : .back
        case .arms: pattern == .elbowExtension ? .triceps : .biceps
        case .posteriorChain:
            switch pattern {
            case .hinge, .kneeFlexion: .hamstrings
            case .hipAbduction: .hipAbductors
            default: .glutes
            }
        }
    }

    /// The big movements a short workout should not lose. Nil for small exercises and the core.
    var movementGroup: MovementGroup? {
        switch muscle {
        case .quads, .posteriorChain: .legs
        case .chest: .push
        case .shoulders: pattern == .verticalPush ? .push : nil
        case .back: mainMuscle == .back ? .pull : nil
        case .core, .arms, .calves, .adductors: nil
        }
    }

    func needsCare(for areas: Set<Limitation>) -> Bool { care.map { !$0.areas.isDisjoint(with: areas) } ?? false }
    /// The user can choose it although it loads a protected area.
    func isChoice(for areas: Set<Limitation>) -> Bool {
        let blocked = avoidFor.intersection(areas)
        return !blocked.isEmpty && care.map { blocked.isSubset(of: $0.areas) } ?? false
    }
    /// Chosen in spite of a protected area, it gets more repetitions and never more weight.
    func adapted(to areas: Set<Limitation>) -> Exercise {
        var exercise = self
        if isChoice(for: areas) { exercise.isLightOnly = true }
        return exercise
    }
}

extension Exercise {
    var name: LocalizedStringResource { text("name") }
    /// The step that matters most.
    var cue: LocalizedStringResource? { technique.map { step($0.cueStep) } }
    var steps: [LocalizedStringResource] { technique.map { (1...max($0.steps, 1)).map(step) } ?? [] }
    var careText: LocalizedStringResource { text("care", table: ResourceNames.techniqueTexts) }
    func cue(for areas: Set<Limitation>) -> LocalizedStringResource? { needsCare(for: areas) ? careText : cue }
    func steps(for areas: Set<Limitation>) -> [LocalizedStringResource] {
        guard let care, needsCare(for: areas) else { return steps }
        return steps.enumerated().map { $0.offset + 1 == care.step ? careText : $0.element }
    }
    var commonMistake: LocalizedStringResource { text("mistake", table: ResourceNames.techniqueTexts) }
    var stopWhen: LocalizedStringResource { text("stop", table: ResourceNames.techniqueTexts) }

    private func step(_ number: Int) -> LocalizedStringResource { text("step\(number)", table: ResourceNames.techniqueTexts) }

    /// Keys follow the ID: "back-squat" becomes "backSquat.name".
    private func text(_ part: String, table: String = ResourceNames.exerciseTexts) -> LocalizedStringResource {
        let words = id.split(separator: "-")
        // A plain string: written as a literal, the parts would become placeholders of another key.
        let key: String = words.dropFirst().reduce(String(words.first ?? "")) { $0 + $1.capitalized } + "." + part
        return LocalizedStringResource(String.LocalizationValue(key), table: table)
    }
}

extension Exercise: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id, muscle, pattern, load, role, level, avoidFor, isTimed, barShare, loadNote, needsSpotter, needsConfirmation, isLightOnly,
            hasClip, technique, barVersion, care
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func flag(_ key: CodingKeys) throws -> Bool { try values.decodeIfPresent(Bool.self, forKey: key) ?? false }
        id = try values.decode(String.self, forKey: .id)
        muscle = try values.decode(MuscleGroup.self, forKey: .muscle)
        pattern = try values.decode(MovementPattern.self, forKey: .pattern)
        load = try values.decode(LoadType.self, forKey: .load)
        role = try values.decode(Role.self, forKey: .role)
        level = try values.decode(Experience.self, forKey: .level, named: Experience.names)
        avoidFor = try values.decodeIfPresent(Set<Limitation>.self, forKey: .avoidFor) ?? []
        isTimed = try flag(.isTimed)
        barShare = try values.decodeIfPresent(Double.self, forKey: .barShare)
        loadNote = try values.decodeIfPresent(LoadNote.self, forKey: .loadNote)
        needsSpotter = try flag(.needsSpotter)
        needsConfirmation = try flag(.needsConfirmation)
        isLightOnly = try flag(.isLightOnly)
        hasClip = try flag(.hasClip)
        technique = try values.decodeIfPresent(Technique.self, forKey: .technique)
        barVersion = try values.decodeIfPresent(String.self, forKey: .barVersion)
        care = try values.decodeIfPresent(ExerciseCare.self, forKey: .care)
        guard (barShare != nil) == (load == .barbell) else {
            throw DecodingError.dataCorruptedError(
                forKey: .barShare, in: values, debugDescription: "\(id): share and load type do not match")
        }
    }
}

private extension Experience {
    /// Saved profiles use numbers. The catalog file uses words.
    static let names = ["beginner": beginner, "intermediate": intermediate, "advanced": advanced]
}

private extension KeyedDecodingContainer {
    func decode<Value>(_ type: Value.Type, forKey key: Key, named names: [String: Value]) throws -> Value {
        guard let value = names[try decode(String.self, forKey: key)] else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "Unknown name")
        }
        return value
    }
}
