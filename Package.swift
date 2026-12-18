// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "MysticLiveScroll",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "MysticCore",
            targets: ["MysticCore"]
        ),
        .library(
            name: "MysticPlatform",
            targets: ["MysticPlatform"]
        ),
        .executable(
            name: "MysticLiveScroll",
            targets: ["MysticApp"]
        )
    ],
    targets: [
        .target(
            name: "MysticCore",
            path: "Sources/MysticCore"
        ),
        .target(
            name: "MysticPlatform",
            dependencies: ["MysticCore"],
            path: "Sources/MysticPlatform"
        ),
        .executableTarget(
            name: "MysticApp",
            dependencies: ["MysticCore", "MysticPlatform"],
            path: "Sources/MysticApp"
        ),
        .testTarget(
            name: "MysticCoreTests",
            dependencies: ["MysticCore"],
            path: "Tests/MysticCoreTests"
        ),
        .testTarget(
            name: "MysticPlatformTests",
            dependencies: ["MysticCore", "MysticPlatform"],
            path: "Tests/MysticPlatformTests"
        )
    ]
)
