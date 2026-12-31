/// The machines the user has met for one exercise. Weights of different machines are never compared.
struct MachineSettings: Codable, Hashable, Sendable {
    private(set) var current = 1
    /// The weight step of each machine. Nil until the user changes it.
    private(set) var stepsKg: [Double?] = [nil]
    /// The heaviest setting of the machines that have one, as the user said. Nil in older plans.
    private(set) var heaviestKg: [Int: Double]?

    var numbers: ClosedRange<Int> { 1...max(stepsKg.count, 1) }
    var stepKg: Double? { step(of: current) }

    func step(of number: Int) -> Double? { stepsKg.indices.contains(number - 1) ? stepsKg[number - 1] : nil }

    func heaviest(of number: Int) -> Double? { heaviestKg?[number] }

    /// - Parameter weight: nil when there is more after all.
    mutating func setHeaviest(_ weight: Double?) {
        var all = heaviestKg ?? [:]
        all[current] = weight
        heaviestKg = all.isEmpty ? nil : all
    }

    mutating func setStep(_ step: Double) { if stepsKg.indices.contains(current - 1) { stepsKg[current - 1] = step } }
    mutating func select(_ number: Int) { if numbers.contains(number) { current = number } }

    mutating func addMachine() {
        stepsKg.append(nil)
        current = stepsKg.count
    }
}
