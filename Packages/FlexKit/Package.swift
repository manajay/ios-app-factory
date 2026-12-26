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
        .library(name: "FlexBridge", targets: ["FlexBridge"]),
        .library(name: "FlexRenderer", targets: ["FlexRenderer"]),
        .library(name: "AgentRuntime", targets: ["AgentRuntime"]),
        .library(name: "CodeWorkspace", targets: ["CodeWorkspace"]),
        .library(name: "PreviewEngine", targets: ["PreviewEngine"]),
        .library(name: "HotReload", targets: ["HotReload"]),
        .library(name: "AgentIntegration", targets: ["AgentIntegration"])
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

        // MARK: - FlexRenderer (JSON IR → SwiftUI interpreter)
        .target(
            name: "FlexRenderer",
            dependencies: [],
            path: "Sources/FlexRenderer",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "FlexRendererTests",
            dependencies: ["FlexRenderer"],
            path: "Tests/FlexRendererTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),

        // MARK: - FlexBridge (5 core Bridge APIs + RenderBridge)
        .target(
            name: "FlexBridge",
            dependencies: [
                "FlexRuntime",
                "FlexRenderer",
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
                "FlexRenderer",
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            path: "Tests/FlexBridgeTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),

        // MARK: - AgentRuntime (LLM client + Agent workflow)
        .target(
            name: "AgentRuntime",
            dependencies: [
                .product(name: "Alamofire", package: "Alamofire")
            ],
            path: "Sources/AgentRuntime",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "AgentRuntimeTests",
            dependencies: ["AgentRuntime"],
            path: "Tests/AgentRuntimeTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),

        // MARK: - CodeWorkspace (File management + version control)
        .target(
            name: "CodeWorkspace",
            dependencies: [],
            path: "Sources/CodeWorkspace",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "CodeWorkspaceTests",
            dependencies: ["CodeWorkspace"],
            path: "Tests/CodeWorkspaceTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),

        // MARK: - PreviewEngine (JSON-based UI rendering)
        .target(
            name: "PreviewEngine",
            dependencies: [],
            path: "Sources/PreviewEngine",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "PreviewEngineTests",
            dependencies: ["PreviewEngine"],
            path: "Tests/PreviewEngineTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),

        // MARK: - HotReload (File watching + IR diffing)
        .target(
            name: "HotReload",
            dependencies: ["FlexRenderer"],
            path: "Sources/HotReload",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "HotReloadTests",
            dependencies: ["HotReload"],
            path: "Tests/HotReloadTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),

        // MARK: - AgentIntegration (End-to-end Agent workflow)
        .target(
            name: "AgentIntegration",
            dependencies: [
                "AgentRuntime",
                "FlexRenderer",
                "HotReload"
            ],
            path: "Sources/AgentIntegration",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "AgentIntegrationTests",
            dependencies: ["AgentIntegration"],
            path: "Tests/AgentIntegrationTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
