// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PaceCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "PaceCore", targets: ["PaceCore", "IntraAPI"])],
    targets: [
        .target(name: "PaceCore"),
        .target(name: "IntraAPI"),
        .testTarget(name: "PaceCoreTests", dependencies: ["PaceCore"]),
        .testTarget(name: "IntraAPITests", dependencies: ["IntraAPI"]),
    ]
)
