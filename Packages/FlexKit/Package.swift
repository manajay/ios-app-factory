// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "FlexKit",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(name: "FlexRuntime", targets: ["FlexRuntime"]),
        .library(name: "FlexBridge", targets: ["FlexBridge"])
    ],
    dependencies: [
        .package(url: "https://github.com/Alamofire/Alamofire.git", from: "5.9.0"),
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0")
    ],
    targets: [
        // MARK: - FlexRuntime (JavaScriptCore wrapper)
        .target(
            name: "FlexRuntime",
            dependencies: [],
            path: "Sources/FlexRuntime",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "FlexRuntimeTests",
            dependencies: ["FlexRuntime"],
            path: "Tests/FlexRuntimeTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),

        // MARK: - FlexBridge (5 core Bridge APIs)
        .target(
            name: "FlexBridge",
            dependencies: [
                "FlexRuntime",
                .product(name: "Alamofire", package: "Alamofire"),
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            path: "Sources/FlexBridge",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "FlexBridgeTests",
            dependencies: [
                "FlexBridge",
                "FlexRuntime",
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            path: "Tests/FlexBridgeTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
