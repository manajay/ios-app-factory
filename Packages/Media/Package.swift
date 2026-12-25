// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Media",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(name: "VideoPlayer", targets: ["VideoPlayer"]),
        .library(name: "VideoPlayerBackend", targets: ["VideoPlayerBackend"]),
        .library(name: "PlaybackProgress", targets: ["PlaybackProgress"]),
        .library(name: "SmartBackendFactory", targets: ["SmartBackendFactory"]),
        .library(name: "VideoCache", targets: ["VideoCache"]),
        .library(name: "PlaybackSync", targets: ["PlaybackSync"]),
        .library(name: "ColorManagement", targets: ["ColorManagement"]),
        .library(name: "VideoRecorder", targets: ["VideoRecorder"]),
        .library(name: "VideoPreloader", targets: ["VideoPreloader"]),
        .library(name: "BeautyFilter", targets: ["BeautyFilter"])
    ],
    dependencies: [
        .package(path: "../Core")
    ],
    targets: [
        // MARK: - IJKMediaFramework (ijkplayer XCFramework)
        // Temporarily disabled for simulator testing
        // .binaryTarget(
        //     name: "IJKMediaFramework",
        //     path: "Frameworks/IJKMediaFramework.xcframework"
        // ),
        
        // MARK: - VideoPlayer (UI layer)
        .target(
            name: "VideoPlayer",
            dependencies: [
                "VideoPlayerBackend",
                "PlaybackProgress",
                "ColorManagement"
            ],
            path: "Sources/VideoPlayer"
        ),
        .testTarget(
            name: "VideoPlayerTests",
            dependencies: ["VideoPlayer", "VideoPlayerBackend"],
            path: "Tests/AppFactoryMediaTests"
        ),

        // MARK: - VideoPlayerBackend (protocol + AVPlayer + ijkplayer impl)
        .target(
            name: "VideoPlayerBackend",
            dependencies: ["PlaybackProgress", "VideoCache", "PlaybackSync"],
            path: "Sources/Backend"
        ),

        // MARK: - PlaybackProgress (state + persistence + MessageBus broadcast)
        .target(
            name: "PlaybackProgress",
            dependencies: [
                .product(name: "Persistence", package: "Core"),
                .product(name: "MessageBus", package: "Core")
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
        ),

        // MARK: - VideoCache (edge caching + LRU eviction)
        .target(
            name: "VideoCache",
            dependencies: [
                .product(name: "FileSystem", package: "Core")
            ],
            path: "Sources/Cache"
        ),
        .testTarget(
            name: "VideoCacheTests",
            dependencies: ["VideoCache"],
            path: "Tests/VideoCacheTests"
        ),

        // MARK: - PlaybackSync (cross-page progress sharing)
        .target(
            name: "PlaybackSync",
            dependencies: [
                "PlaybackProgress",
                .product(name: "MessageBus", package: "Core"),
                .product(name: "ReactiveKit", package: "Core")
            ],
            path: "Sources/Sync"
        ),
        .testTarget(
            name: "PlaybackSyncTests",
            dependencies: ["PlaybackSync"],
            path: "Tests/PlaybackSyncTests"
        ),

        // MARK: - ColorManagement (HDR detection + tonemapping)
        .target(
            name: "ColorManagement",
            dependencies: [],
            path: "Sources/Color"
        ),
        .testTarget(
            name: "ColorManagementTests",
            dependencies: ["ColorManagement"],
            path: "Tests/ColorManagementTests"
        ),

        // MARK: - VideoRecorder (camera capture + segment recording)
        .target(
            name: "VideoRecorder",
            dependencies: [],
            path: "Sources/VideoRecorder"
        ),
        .testTarget(
            name: "VideoRecorderTests",
            dependencies: ["VideoRecorder"],
            path: "Tests/VideoRecorderTests"
        ),

        // MARK: - VideoPreloader (preload strategy + cache coordination)
        .target(
            name: "VideoPreloader",
            dependencies: [],
            path: "Sources/VideoPreloader"
        ),
        .testTarget(
            name: "VideoPreloaderTests",
            dependencies: ["VideoPreloader"],
            path: "Tests/VideoPreloaderTests"
        ),

        // MARK: - BeautyFilter (Metal-based image processing)
        .target(
            name: "BeautyFilter",
            dependencies: [],
            path: "Sources/BeautyFilter"
        ),
        .testTarget(
            name: "BeautyFilterTests",
            dependencies: ["BeautyFilter"],
            path: "Tests/BeautyFilterTests"
        )
    ]
)
