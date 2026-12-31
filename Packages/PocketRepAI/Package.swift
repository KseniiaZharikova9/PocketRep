// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PocketRepAI",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "PersonalAbility", targets: ["PersonalAbility"]),
        .library(name: "MovementChoice", targets: ["MovementChoice"]),
    ],
    targets: [
        .target(name: "PersonalAbility"),
        .target(name: "MovementChoice", resources: [.process("Resources")]),
        .testTarget(name: "PersonalAbilityTests", dependencies: ["PersonalAbility"]),
        .testTarget(name: "MovementChoiceTests", dependencies: ["MovementChoice"], resources: [.process("Resources")]),
    ],
    swiftLanguageModes: [.v6]
)
