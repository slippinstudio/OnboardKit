// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OnboardKit",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "OnboardKit",
            targets: ["OnboardKit"]
        )
    ],
    targets: [
        .target(
            name: "OnboardKit",
            path: "Sources/OnboardKit"
        ),
        .testTarget(
            name: "OnboardKitTests",
            dependencies: ["OnboardKit"],
            path: "Tests/OnboardKitTests"
        )
    ]
)
