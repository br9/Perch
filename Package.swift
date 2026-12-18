// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Perch",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "HelperAPI"),
        .executableTarget(name: "Perch", dependencies: ["HelperAPI"]),
        .executableTarget(name: "PerchRuler", dependencies: ["HelperAPI"]),
        .executableTarget(name: "PerchMedia", dependencies: ["HelperAPI"]),
        .testTarget(name: "PerchTests", dependencies: ["Perch"]),
    ],
    swiftLanguageModes: [.v5]
)
