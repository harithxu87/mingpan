// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MingPan",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .library(name: "MingPanCore", targets: ["MingPanCore"]),
        .executable(name: "MingPan", targets: ["MingPan"]),
        .executable(name: "mingpan-cli", targets: ["MingPanCLI"])
    ],
    targets: [
        .target(name: "MingPanCore"),
        .executableTarget(name: "MingPan", dependencies: ["MingPanCore"]),
        .executableTarget(name: "MingPanCLI", dependencies: ["MingPanCore"]),
        .testTarget(name: "MingPanCoreTests", dependencies: ["MingPanCore"], resources: [.copy("Fixtures")])
    ],
    swiftLanguageVersions: [.v5]
)
