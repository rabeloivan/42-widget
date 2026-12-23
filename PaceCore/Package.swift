// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PaceCore",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "PaceCore", targets: ["PaceCore", "IntraAPI"])],
    targets: [
        .target(name: "PaceCore"),
        // Plain .strings: a String Catalog does not build without Xcode.
        .target(name: "IntraAPI", resources: [.process("en.lproj"), .process("pt-PT.lproj")]),
        .testTarget(name: "PaceCoreTests", dependencies: ["PaceCore"]),
        .testTarget(name: "IntraAPITests", dependencies: ["IntraAPI"]),
    ]
)
