/// What the ranking looks at in a person.
public struct RankingPerson: Sendable, Equatable {
    public enum Sex: String, Sendable { case male, female }

    /// Nil when it is not known.
    public let sex: Sex?
    public let age: Int
    /// Has trained with weights before.
    public let isTrained: Bool

    public init(sex: Sex?, age: Int, isTrained: Bool) {
        self.sex = sex
        self.age = age
        self.isTrained = isTrained
    }
}
