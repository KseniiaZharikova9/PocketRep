import Foundation

/// How to do an exercise. The texts are in Technique.xcstrings.
struct Technique: Decodable, Sendable {
    let steps: Int
    let cueStep: Int
    let sources: [URL]
}
