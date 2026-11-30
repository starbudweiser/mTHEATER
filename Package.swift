// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "mTHEATER",
    defaultLocalization: "fr",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "mTHEATER", targets: ["mTHEATER"])
    ],
    targets: [
        .executableTarget(
            name: "mTHEATER",
            path: "Sources/mTHEATER"
        ),
        .testTarget(
            name: "mTHEATERTests",
            dependencies: ["mTHEATER"],
            path: "Tests/mTHEATERTests"
        )
    ]
)
