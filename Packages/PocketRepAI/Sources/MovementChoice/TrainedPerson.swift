/// What the model looks at in a person. Nil is for what is not known: many articles leave something out.
public struct TrainedPerson: Sendable, Hashable {
    public enum Sex: String, Sendable { case male, female }

    public let sex: Sex?
    public let age: Int?
    /// Has trained with weights before.
    public let isTrained: Bool?

    public init(sex: Sex?, age: Int?, isTrained: Bool?) {
        self.sex = sex
        self.age = age
        self.isTrained = isTrained
    }
}
