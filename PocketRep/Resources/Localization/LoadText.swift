import Foundation

/// How a weight is written for each kind of equipment.
struct LoadText {
    let load: LoadType
    let locale: Locale

    /// Shown above the buttons that change the weight.
    var title: LocalizedStringResource {
        switch load.rules.entry {
        case .perHand: .workoutWeightPerHand
        case .perSide: .workoutPlatesPerSide
        case .help: .workoutAssistance
        case .total, .none: .workoutWeight
        }
    }

    /// Names the weight that is saved, which is the whole load or the weight in one hand.
    static func measure(_ load: LoadType) -> LocalizedStringResource {
        switch load.rules.entry {
        case .perHand: .workoutWeightPerHand
        case .help: .workoutAssistance
        case .total, .perSide, .none: .workoutWeight
        }
    }

    /// The number the user sets, such as the plates on one side.
    func value(_ weightKg: Double?) -> String {
        guard let weightKg else { return LocalizedStringResource.workoutWeightEmpty.string(in: locale) }
        return Units.weight(load.rules.entry == .perSide ? weightKg / LoadRules.numberOfLoadedSides : weightKg, locale: locale)
    }

    /// The weight to save for a number the user typed.
    func weightKg(typed number: Double) -> Double { locale.weightUnit.inKilograms(number * numberOfSides) }

    private var numberOfSides: Double { load.rules.entry == .perSide ? LoadRules.numberOfLoadedSides : 1 }

    /// What the number adds up to, where that is not obvious.
    func detail(_ weightKg: Double) -> LocalizedStringResource? {
        let total = Units.weight(weightKg, locale: locale)
        switch load {
        case .plates: return .workoutPlatesTotal(weight: total)
        case .smith: return .workoutSmithTotal(weight: total)
        case .barbell:
            guard let bar = load.rules(in: locale.weightUnit).emptyBarKg, weightKg > bar else { return nil }
            return .workoutBarAndPlates(
                bar: Units.weight(bar, locale: locale),
                plates: Units.weight((weightKg - bar) / LoadRules.numberOfLoadedSides, locale: locale))
        case .bodyweight, .dumbbells, .singleDumbbell, .stack, .cable, .assistance: return nil
        }
    }

    /// Above a first weight that nobody has tried yet.
    var firstTitle: LocalizedStringResource {
        switch load {
        case .stack, .cable: .dayFactLoadStack
        case .dumbbells: .dayFactLoadPerHand
        case .singleDumbbell: .dayFactLoadOneDumbbell
        case .barbell: .dayFactLoadBar
        case .plates, .smith: .dayFactLoadPerSide
        case .assistance: .dayFactLoadHelp
        case .bodyweight: .dayFactLoad
        }
    }

    /// The first weight in words, with what to do when it is wrong.
    func start(_ weightKg: Double) -> LocalizedStringResource {
        let weight = value(weightKg)
        switch load {
        case .stack, .cable: return .progressionStartStack(weight: weight)
        case .dumbbells: return .progressionStartPerHand(weight: weight)
        case .singleDumbbell: return .progressionStartOneDumbbell(weight: weight)
        case .barbell: return .progressionStartBar(weight: weight)
        case .plates, .smith: return weightKg > 0 ? .progressionStartPerSide(weight: weight) : .progressionStartNoPlates(weight: weight)
        case .assistance: return .progressionStartHelp(weight: weight)
        case .bodyweight: return .progressionFirstTime
        }
    }

    /// A standard bar in the gym of the user.
    static func emptyBar(_ locale: Locale) -> String {
        Units.weight(LoadType.barbell.rules(in: locale.weightUnit).emptyBarKg ?? 0, locale: locale)
    }

    /// What the number leaves out. The total under the buttons already says it for plates.
    func note(_ exercise: Exercise, weightKg: Double) -> LocalizedStringResource? {
        if let bar = load.rules(in: locale.weightUnit).emptyBarKg, weightKg < bar {
            return .loadNoteLightBar(bar: Units.weight(bar, locale: locale))
        }
        return exercise.loadNote?.text ?? (load == .barbell ? .loadNoteBarIncluded : nil)
    }
}

extension LoadNote {
    var text: LocalizedStringResource {
        switch self {
        case .seatNotIncluded: .loadNoteSeat
        case .sledNotIncluded: .loadNoteSled
        case .barNotIncluded: .loadNoteBar
        case .leverNotIncluded: .loadNoteLever
        case .onePost: .loadNoteOnePost
        case .oneLeg: .loadNoteOneLeg
        case .eachSide: .loadNoteEachSide
        case .pulleysDiffer: .loadNotePulleys
        case .machinesDiffer: .loadNoteMachines
        case .standOnBlocks: .loadNoteBlocks
        }
    }
}

extension WeightSuggestion {
    /// - Parameter steps: of the user's own machine, if it is known.
    func text(for exercise: Exercise, steps: WeightSteps? = nil, locale: Locale) -> LocalizedStringResource {
        guard reason == .firstTime, let weightKg else { return reason.text }
        let text = LoadText(load: exercise.load, locale: locale)
        // There is nothing lighter to take.
        let isLowest = !(steps ?? WeightSteps(exercise, unit: locale.weightUnit)).canGetEasier(from: weightKg) && weightKg > 0
        return isLowest ? .progressionStartLowest(weight: text.value(weightKg)) : text.start(weightKg)
    }

    /// A weight from the table or the empty bar, not from the user's own sets.
    var isFirstGuess: Bool { reason == .firstTime || reason == .emptyBar }
}
