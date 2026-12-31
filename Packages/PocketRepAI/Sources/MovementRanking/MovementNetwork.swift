import Foundation

/// A small network with a direct path and one hidden layer. It gives every movement a score.
struct MovementNetwork: Decodable {
    let directWeights: [[Double]]
    let directBiases: [Double]
    let hiddenWeights: [[Double]]
    let hiddenBiases: [Double]
    let outputWeights: [[Double]]
    let outputBiases: [Double]

    private enum CodingKeys: String, CodingKey {
        case directWeights = "wideWeight", directBiases = "wideBias"
        case hiddenWeights = "hiddenWeight", hiddenBiases = "hiddenBias"
        case outputWeights = "outWeight", outputBiases = "outBias"
    }

    func fits(inputCount: Int, outputCount: Int) -> Bool {
        directWeights.count == outputCount && directBiases.count == outputCount && outputWeights.count == outputCount
            && outputBiases.count == outputCount
            && hiddenWeights.count == hiddenBiases.count
            && directWeights.allSatisfy { $0.count == inputCount } && hiddenWeights.allSatisfy { $0.count == inputCount }
            && outputWeights.allSatisfy { $0.count == hiddenBiases.count }
    }

    /// The logarithm of the share each movement gets.
    func logarithmicShares(for inputs: [Double]) -> [Double] {
        let hidden = zip(hiddenWeights, hiddenBiases).map { weights, bias in max(0, Self.weightedSum(weights, inputs) + bias) }
        let scores = directWeights.indices.map { movement in
            Self.weightedSum(directWeights[movement], inputs) + directBiases[movement] + Self.weightedSum(outputWeights[movement], hidden)
                + outputBiases[movement]
        }
        // Measured from the highest score, so no exponential gets too large.
        let highest = scores.max() ?? 0
        let logarithmOfSum = highest + log(scores.reduce(0) { sum, score in sum + exp(score - highest) })
        return scores.map { $0 - logarithmOfSum }
    }

    private static func weightedSum(_ weights: [Double], _ values: [Double]) -> Double {
        zip(weights, values).reduce(0) { sum, pair in sum + pair.0 * pair.1 }
    }
}
