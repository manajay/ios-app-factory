// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "UserFeature",
    platforms: [.iOS(.v15)],
    products: [
        // Interface 层 - 其他模块依赖这个
        .library(name: "UserInterface", targets: ["UserInterface"]),
        // Impl 层 - 只有装配根依赖
        .library(name: "UserImpl", targets: ["UserImpl"])
    ],
    dependencies: [
        // 依赖 Core 层的 ServiceRegistry
    ],
    targets: [
        // Interface Target - 只包含协议和 DTO
        .target(
            name: "UserInterface",
            dependencies: [],
            path: "Sources/UserInterface"
        ),
        // Impl Target - 包含实现
        .target(
            name: "UserImpl",
            dependencies: ["UserInterface"],
            path: "Sources/UserImpl"
        ),
        .testTarget(
            name: "UserFeatureTests",
            dependencies: ["UserImpl", "UserInterface"],
            path: "Tests/UserFeatureTests"
        )
    ]
)
