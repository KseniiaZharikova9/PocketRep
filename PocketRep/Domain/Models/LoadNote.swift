import Foundation

/// Said next to the weight, because equipment differs.
enum LoadNote: String, Decodable, CaseIterable, Sendable {
    case seatNotIncluded, sledNotIncluded, barNotIncluded, leverNotIncluded, onePost, oneLeg, eachSide, pulleysDiffer, machinesDiffer,
        standOnBlocks
}
