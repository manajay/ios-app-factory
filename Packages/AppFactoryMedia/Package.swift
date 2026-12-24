// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AppFactoryMedia",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(name: "VideoPlayer", targets: ["VideoPlayer"]),
        .library(name: "VideoPlayerBackend", targets: ["VideoPlayerBackend"]),
        .library(name: "PlaybackProgress", targets: ["PlaybackProgress"]),
        .library(name: "SmartBackendFactory", targets: ["SmartBackendFactory"])
    ],
    dependencies: [
        .package(path: "../AppFactoryCore")
    ],
    targets: [
        // MARK: - VideoPlayer (UI layer)
        .target(
            name: "VideoPlayer",
            dependencies: [
                "VideoPlayerBackend",
                "PlaybackProgress"
            ],
            path: "Sources/VideoPlayer"
        ),
        .testTarget(
            name: "VideoPlayerTests",
            dependencies: ["VideoPlayer", "VideoPlayerBackend"],
            path: "Tests/AppFactoryMediaTests"
        ),

        // MARK: - VideoPlayerBackend (protocol + AVPlayer impl)
        .target(
            name: "VideoPlayerBackend",
            dependencies: ["PlaybackProgress"],
            path: "Sources/Backend"
        ),

        // MARK: - PlaybackProgress (state + persistence)
        .target(
            name: "PlaybackProgress",
            dependencies: [
                .product(name: "Persistence", package: "AppFactoryCore")
            ],
            path: "Sources/Progress"
        ),
        .testTarget(
            name: "PlaybackProgressTests",
            dependencies: ["PlaybackProgress"],
            path: "Tests/PlaybackProgressTests"
        ),

        // MARK: - SmartBackendFactory (environment-aware factory)
        .target(
            name: "SmartBackendFactory",
            dependencies: ["VideoPlayerBackend"],
            path: "Sources/Factory"
        ),
        .testTarget(
            name: "SmartBackendFactoryTests",
            dependencies: ["SmartBackendFactory", "VideoPlayerBackend"],
            path: "Tests/SmartBackendFactoryTests"
        )
    ]
)
