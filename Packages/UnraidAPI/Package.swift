// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "UnraidAPI",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "UnraidAPI", targets: ["UnraidAPI"])
    ],
    targets: [
        .target(name: "UnraidAPI"),
        .testTarget(name: "UnraidAPITests", dependencies: ["UnraidAPI"]),
    ],
    swiftLanguageModes: [.v6]
)
