// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ArrayedDemo",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "ArrayedDemo", targets: ["ArrayedDemo"])
    ],
    dependencies: [
        .package(path: "../UnraidAPI")
    ],
    targets: [
        .target(
            name: "ArrayedDemo",
            dependencies: [.product(name: "UnraidAPI", package: "UnraidAPI")],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "ArrayedDemoTests",
            dependencies: ["ArrayedDemo", .product(name: "UnraidAPI", package: "UnraidAPI")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
