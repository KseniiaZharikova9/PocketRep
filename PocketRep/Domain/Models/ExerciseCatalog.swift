/// The exercises plans are built from, in the order they are preferred. Passed in, so tests can use their own.
struct ExerciseCatalog: Sendable {
    /// The ones that can be planned or chosen.
    let exercises: [Exercise]
    private let byID: [Exercise.ID: Exercise]

    /// If an id appears twice, the first exercise wins.
    init(_ all: [Exercise]) {
        exercises = all.filter { $0.role != .archived }
        byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Also finds archived exercises, for old workouts.
    subscript(id: Exercise.ID) -> Exercise? { byID[id] }

    var archivedIDs: Set<Exercise.ID> { Set(byID.values.filter { $0.role == .archived }.map(\.id)) }
}

extension ExerciseCatalog: Decodable {
    private enum CodingKeys: String, CodingKey { case exercises }

    init(from decoder: any Decoder) throws {
        self.init(try decoder.container(keyedBy: CodingKeys.self).decode([Exercise].self, forKey: .exercises))
    }

}
