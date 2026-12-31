import Foundation

struct StartingWeightRules: Decodable, Sendable {
    enum Action: String, Decodable, Sendable { case lower, keep, raiseOneStep, raiseToCap }

    struct Answer: Decodable, Sendable {
        let firstSetAnswer: FirstSetAnswer
        let action: Action
        let source: String

        private enum CodingKeys: String, CodingKey {
            case action, source
            case firstSetAnswer = "repsLeft"
        }
    }

    /// When the barbell version is offered. A choice of this app until sourced rules replace it.
    struct BarbellOffer: Decodable, Sendable {
        /// Weight moved with dumbbells, as a share of the empty bar. At least 1.
        let shareOfEmptyBar: Double
        let workouts: Int
        /// Part of the estimate that has to be above the bar when the app plans it without asking. At most 1.
        let shareOfEstimate: Double
        let source: String

        private enum CodingKeys: String, CodingKey {
            case shareOfEmptyBar, shareOfEstimate, source
            case workouts = "sessions"
        }
    }

    let version: Int
    let barbellOffer: BarbellOffer
    let afterFirstSet: [Answer]

    /// Used when the file cannot be read. The most careful choice: no raises.
    static let careful = StartingWeightRules(
        version: 0,
        barbellOffer: BarbellOffer(shareOfEmptyBar: 1.5, workouts: 3, shareOfEstimate: 0.5, source: "fallback"),
        afterFirstSet: [Answer(firstSetAnswer: .zeroToOne, action: .lower, source: "fallback")]
    )
}

extension StartingWeightRules {
    private enum CodingKeys: String, CodingKey { case version, barbellOffer, afterFirstSet }

    /// Also refuses numbers that would be unsafe.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decode(Int.self, forKey: .version)
        afterFirstSet = try values.decode([Answer].self, forKey: .afterFirstSet)
        barbellOffer = try values.decode(BarbellOffer.self, forKey: .barbellOffer)
        guard barbellOffer.shareOfEmptyBar >= 1, barbellOffer.workouts >= 1, 0 < barbellOffer.shareOfEstimate,
            barbellOffer.shareOfEstimate <= 1
        else {
            throw DecodingError.dataCorruptedError(forKey: .barbellOffer, in: values, debugDescription: "Offer comes too early")
        }
    }
}
