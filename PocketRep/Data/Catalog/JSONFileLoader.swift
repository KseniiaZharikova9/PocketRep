import Foundation

enum JSONFileError: Error, Equatable {
    case missing(String)
    case invalid(String)
}

/// Reads training rules that are kept as data, so they can change without changing code.
struct JSONFileLoader<Rules: Decodable> {
    let name: String
    var bundle = Bundle.main

    func load() throws(JSONFileError) -> Rules {
        guard let url = bundle.url(forResource: name, withExtension: ResourceNames.trainingDataExtension) else { throw .missing(name) }
        do {
            return try Self.decode(try Data(contentsOf: url))
        } catch {
            throw .invalid(name)
        }
    }

    static func decode(_ data: Data) throws -> Rules { try JSONDecoder().decode(Rules.self, from: data) }
}
