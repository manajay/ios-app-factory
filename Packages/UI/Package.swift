// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "UI",
    platforms: [
        .iOS(.v15),
        .macOS(.v12)
    ],
    products: [
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "Components", targets: ["Components"]),
        .library(name: "ImageLoader", targets: ["ImageLoader"]),
        .library(name: "Router", targets: ["Router"]),
        .library(name: "LayoutKit", targets: ["LayoutKit"]),
        .library(name: "AnimationKit", targets: ["AnimationKit"]),
        .library(name: "RichTextKit", targets: ["RichTextKit"]),
        .library(name: "SwipeKit", targets: ["SwipeKit"]),
        .library(name: "ShareKit", targets: ["ShareKit"])
    ],
    dependencies: [
        .package(url: "https://github.com/onevcat/Kingfisher.git", from: "7.12.0"),
        .package(path: "../Core")
    ],
    targets: [
        .target(
            name: "DesignSystem",
            path: "Sources/DesignSystem"
        ),
        .testTarget(
            name: "DesignSystemTests",
            dependencies: ["DesignSystem"],
            path: "Tests/DesignSystemTests"
        ),
        .target(
            name: "Components",
            dependencies: ["DesignSystem"],
            path: "Sources/Components"
        ),
        .testTarget(
            name: "ComponentsTests",
            dependencies: ["Components"],
            path: "Tests/ComponentsTests"
        ),
        .target(
            name: "ImageLoader",
            dependencies: [
                .product(name: "Kingfisher", package: "Kingfisher")
            ],
            path: "Sources/ImageLoader"
        ),
        .testTarget(
            name: "ImageLoaderTests",
            dependencies: ["ImageLoader"],
            path: "Tests/ImageLoaderTests"
        ),
        .target(
            name: "Router",
            dependencies: [
                .product(name: "DI", package: "Core")
            ],
            path: "Sources/Router"
        ),
        .testTarget(
            name: "RouterTests",
            dependencies: ["Router"],
            path: "Tests/RouterTests"
        ),
        .target(
            name: "LayoutKit",
            path: "Sources/LayoutKit"
        ),
        .testTarget(
            name: "LayoutKitTests",
            dependencies: ["LayoutKit"],
            path: "Tests/LayoutKitTests"
        ),
        .target(
            name: "AnimationKit",
            path: "Sources/AnimationKit"
        ),
        .testTarget(
            name: "AnimationKitTests",
            dependencies: ["AnimationKit"],
            path: "Tests/AnimationKitTests"
        ),
        .target(
            name: "RichTextKit",
            path: "Sources/RichTextKit"
        ),
        .testTarget(
            name: "RichTextKitTests",
            dependencies: ["RichTextKit"],
            path: "Tests/RichTextKitTests"
        ),
        .target(
            name: "SwipeKit",
            path: "Sources/SwipeKit"
        ),
        .target(
            name: "ShareKit",
            path: "Sources/ShareKit"
        ),
        .testTarget(
            name: "ShareKitTests",
            dependencies: ["ShareKit"],
            path: "Tests/ShareKitTests"
        )
    ]
)
