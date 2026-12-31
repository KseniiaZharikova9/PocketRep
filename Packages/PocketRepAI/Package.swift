// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PocketRepAI",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "PersonalAbility", targets: ["PersonalAbility"]),
        .library(name: "MovementRanking", targets: ["MovementRanking"]),
    ],
    targets: [
        .target(name: "PersonalAbility"),
        .target(name: "MovementRanking", resources: [.process("Resources")]),
        .testTarget(name: "PersonalAbilityTests", dependencies: ["PersonalAbility"]),
        .testTarget(name: "MovementRankingTests", dependencies: ["MovementRanking"], resources: [.process("Resources")]),
    ],
    swiftLanguageModes: [.v6]
)
