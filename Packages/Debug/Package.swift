// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Debug",
    platforms: [
        .iOS(.v13)
    ],
    products: [
        .library(name: "DebugPanel", targets: ["DebugPanel"]),
        .library(name: "NetworkInspector", targets: ["NetworkInspector"]),
        .library(name: "PerformanceMonitor", targets: ["PerformanceMonitor"]),
        .library(name: "AgentDebugKit", targets: ["AgentDebugKit"])
    ],
    dependencies: [],
    targets: [
        .target(
            name: "DebugPanel",
            dependencies: [],
            path: "Sources/DebugPanel"
        ),
        .target(
            name: "NetworkInspector",
            dependencies: [],
            path: "Sources/NetworkInspector"
        ),
        .target(
            name: "PerformanceMonitor",
            dependencies: [],
            path: "Sources/PerformanceMonitor"
        ),
        .target(
            name: "AgentDebugKit",
            dependencies: ["NetworkInspector"],
            path: "Sources/AgentDebugKit"
        ),
        .testTarget(
            name: "AgentDebugKitTests",
            dependencies: ["AgentDebugKit"],
            path: "Tests/AgentDebugKitTests"
        )
    ]
)
