// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Reword",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "RewordCore",
            targets: ["RewordCore"]
        ),
        .library(
            name: "RewordApp",
            targets: ["RewordApp"]
        ),
        .library(
            name: "RewordKeyboard",
            targets: ["RewordKeyboard"]
        ),
    ],
    targets: [
        .target(
            name: "RewordCore",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
        .target(
            name: "RewordApp",
            dependencies: ["RewordCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
        .target(
            name: "RewordKeyboard",
            dependencies: ["RewordCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
