/// How an exercise is loaded. Everything that differs between the kinds is in `LoadRules`.
enum LoadType: String, Codable, CaseIterable, Sendable {
    case bodyweight, dumbbells, singleDumbbell, barbell, smith, plates, stack, cable
    /// The weight helps. More of it makes the exercise easier.
    case assistance
}

struct LoadRules: Sendable {
    /// A bar carries the same weight on its left and its right end.
    static let numberOfLoadedSides = 2.0
    static let numberOfHands = 2.0

    /// What the number on the screen means. Weights are always saved as the whole load, or per hand.
    enum Entry: Sendable { case none, total, perHand, perSide, help }

    let equipment: Equipment
    let entry: Entry
    let stepKg: Double
    /// Offered on machines, where the step differs from one to the next.
    var stepChoicesKg: [Double] = []
    /// Nil means one step: a stack always moves at least its first plate.
    var lightestKg: Double? = 0
    /// The weight of an empty standard bar.
    var emptyBarKg: Double?
    /// Heavier dumbbells come in larger steps.
    var coarse: Coarse?
    /// The lightest thing to pick up. Below it, the movement is done without a weight. Nil means `lightestKg`.
    var lowestToLiftKg: Double?

    struct Coarse: Sendable {
        let fromKg: Double
        let stepKg: Double
    }

    var isMachine: Bool { !stepChoicesKg.isEmpty }
    /// Its last plate is the end. Loaded machines take more plates.
    var hasPlateStack: Bool { isMachine && entry == .total }
}

extension LoadType {
    /// Ordinary gym equipment, in kilograms.
    private enum Gym {
        static let emptyBar = 20.0
        /// Zero would mean no bar at all. Lighter bars weigh 10 or 15 kg.
        static let lightestBar = 10.0
        static let barbellStep = 2.5
        static let lightestDumbbell = 2.0
        static let dumbbellStep = 1.0
        static let heavyDumbbells = LoadRules.Coarse(fromKg: 10, stepKg: 2)
        static let stackStep = 5.0
        static let stackStepChoices = [1.0, 2.5, 5, 7.5, 10]
        static let cableStep = 2.5
        static let plateStep = 5.0
        static let plateStepChoices = [2.5, 5, 10, 20]
        static let assistanceStep = 5.0
        static let stepWithoutWeight = 1.0
    }

    var rules: LoadRules {
        switch self {
        case .bodyweight: LoadRules(equipment: .bodyweight, entry: .none, stepKg: Gym.stepWithoutWeight)
        case .dumbbells:
            LoadRules(
                equipment: .dumbbells, entry: .perHand, stepKg: Gym.dumbbellStep, coarse: Gym.heavyDumbbells,
                lowestToLiftKg: Gym.lightestDumbbell)
        case .singleDumbbell:
            LoadRules(
                equipment: .dumbbells, entry: .total, stepKg: Gym.dumbbellStep, coarse: Gym.heavyDumbbells,
                lowestToLiftKg: Gym.lightestDumbbell)
        case .barbell:
            LoadRules(equipment: .barbell, entry: .total, stepKg: Gym.barbellStep, lightestKg: Gym.lightestBar, emptyBarKg: Gym.emptyBar)
        case .smith, .plates: LoadRules(equipment: .machine, entry: .perSide, stepKg: Gym.plateStep, stepChoicesKg: Gym.plateStepChoices)
        case .stack:
            LoadRules(equipment: .machine, entry: .total, stepKg: Gym.stackStep, stepChoicesKg: Gym.stackStepChoices, lightestKg: nil)
        case .cable:
            LoadRules(equipment: .cable, entry: .total, stepKg: Gym.cableStep, stepChoicesKg: Gym.stackStepChoices, lightestKg: nil)
        case .assistance: LoadRules(equipment: .machine, entry: .help, stepKg: Gym.assistanceStep, stepChoicesKg: Gym.stackStepChoices)
        }
    }
}
