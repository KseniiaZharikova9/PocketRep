import Foundation

/// How long and how fast, from WalkRules.json.
struct WalkRules: Decodable, Sendable {
    struct Speeds: Decodable, Sendable {
        private enum CodingKeys: String, CodingKey { case age65plus }

        let levels: WeightByExperience
        let age65plus: Double

        init(from decoder: any Decoder) throws {
            levels = try WeightByExperience(from: decoder)
            age65plus = try decoder.container(keyedBy: CodingKeys.self).decode(Double.self, forKey: .age65plus)
        }

        func speed(for profile: UserProfile) -> Double {
            profile.age >= WalkRules.ageFromWhichWalkIsSlower ? age65plus : levels[profile.experience]
        }
    }

    private static let ageFromWhichWalkIsSlower = 65

    let minutes: Int
    /// The walk before the exercises when time is short.
    let shortMinutesBefore: Int
    let before: Speeds
    let after: Speeds

    func usual(for profile: UserProfile) -> Walks {
        Walks(
            before: Walk(minutes: minutes, speedKmh: before.speed(for: profile)),
            after: Walk(minutes: minutes, speedKmh: after.speed(for: profile)))
    }

    /// Shorter versions, the longest first. The last one is used when exercises have to go too.
    func shorter(than walks: Walks) -> [Walks] {
        var short = walks
        short.before?.minutes = min(shortMinutesBefore, walks.before?.minutes ?? 0)
        return [short, Walks(before: short.before)]
    }
}
