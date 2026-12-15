// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Klick",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "KlickCore",
            targets: ["KlickCore"]
        ),
        .executable(
            name: "Klick",
            targets: ["Klick"]
        )
    ],
    targets: [
        .target(
            name: "KlickCore",
            path: "Sources/KlickCore"
        ),
        .executableTarget(
            name: "Klick",
            dependencies: ["KlickCore"],
            path: "Sources/Klick"
        ),
        .testTarget(
            name: "KlickCoreTests",
            dependencies: ["KlickCore"],
            path: "Tests/KlickCoreTests"
        )
    ]
)
