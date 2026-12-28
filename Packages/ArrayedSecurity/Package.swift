// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ArrayedSecurity",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "ArrayedSecurity", targets: ["ArrayedSecurity"])
    ],
    dependencies: [
        .package(path: "../UnraidAPI")
    ],
    targets: [
        .target(
            name: "ArrayedSecurity",
            dependencies: [.product(name: "UnraidAPI", package: "UnraidAPI")]
        ),
        .testTarget(
            name: "ArrayedSecurityTests",
            dependencies: ["ArrayedSecurity", .product(name: "UnraidAPI", package: "UnraidAPI")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
