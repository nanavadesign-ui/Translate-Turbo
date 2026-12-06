// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "TranslaterTurbo",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(
            name: "TranslaterTurboCore",
            targets: ["TranslaterTurboCore"]
        ),
        .executable(
            name: "TranslaterTurbo",
            targets: ["TranslaterTurbo"]
        )
    ],
    targets: [
        .target(
            name: "TranslaterTurboCore",
            path: "Sources/TranslaterTurboCore"
        ),
        .executableTarget(
            name: "TranslaterTurbo",
            dependencies: ["TranslaterTurboCore"],
            path: "Sources/TranslaterTurbo"
        ),
        .testTarget(
            name: "TranslaterTurboCoreTests",
            dependencies: ["TranslaterTurboCore"],
            path: "Tests/TranslaterTurboCoreTests"
        )
    ]
)
