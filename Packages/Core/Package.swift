// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Core",
    platforms: [
        .iOS(.v15),
        .macOS(.v12)
    ],
    products: [
        .library(name: "Networking", targets: ["Networking"]),
        .library(name: "AppFactoryLogging", targets: ["AppFactoryLogging"]),
        .library(name: "Persistence", targets: ["Persistence"]),
        .library(name: "FileSystem", targets: ["FileSystem"]),
        .library(name: "Keychain", targets: ["Keychain"]),
        .library(name: "Analytics", targets: ["Analytics"]),
        .library(name: "DI", targets: ["DI"]),
        .library(name: "CrashReporter", targets: ["CrashReporter"]),
        .library(name: "AppState", targets: ["AppState"]),
        .library(name: "ResourceLoader", targets: ["ResourceLoader"]),
        .library(name: "ReactiveKit", targets: ["ReactiveKit"]),
        .library(name: "MessageBus", targets: ["MessageBus"]),
        .library(name: "AOPKit", targets: ["AOPKit"]),
        .library(name: "LaunchKit", targets: ["LaunchKit"]),
        .library(name: "Localization", targets: ["Localization"]),
        .library(name: "StateMachine", targets: ["StateMachine"]),
        .library(name: "SecurityKit", targets: ["SecurityKit"]),
        .library(name: "WebSocketKit", targets: ["WebSocketKit"]),
        .library(name: "ServiceRegistry", targets: ["ServiceRegistry"]),
        .library(name: "Permission", targets: ["Permission"])
    ],
    dependencies: [
        .package(url: "https://github.com/Alamofire/Alamofire.git", from: "5.9.0"),
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0"),
        .package(url: "https://github.com/CocoaLumberjack/CocoaLumberjack.git", from: "3.8.0")
    ],
    targets: [
        .target(
            name: "Networking",
            dependencies: [
                .product(name: "Alamofire", package: "Alamofire")
            ],
            path: "Sources/Networking"
        ),
        .testTarget(
            name: "NetworkingTests",
            dependencies: ["Networking"],
            path: "Tests/NetworkingTests"
        ),
        .target(
            name: "AppFactoryLogging",
            dependencies: [
                .product(name: "CocoaLumberjackSwift", package: "CocoaLumberjack")
            ],
            path: "Sources/Logging"
        ),
        .testTarget(
            name: "AppFactoryLoggingTests",
            dependencies: ["AppFactoryLogging"],
            path: "Tests/LoggingTests"
        ),
        .target(
            name: "Persistence",
            dependencies: [
                .product(name: "GRDB", package: "GRDB.swift"),
                "ReactiveKit"
            ],
            path: "Sources/Persistence"
        ),
        .testTarget(
            name: "PersistenceTests",
            dependencies: [
                "Persistence",
                "ReactiveKit",
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            path: "Tests/PersistenceTests"
        ),
        .target(
            name: "FileSystem",
            path: "Sources/FileSystem"
        ),
        .testTarget(
            name: "FileSystemTests",
            dependencies: ["FileSystem"],
            path: "Tests/FileSystemTests"
        ),
        .target(
            name: "Keychain",
            path: "Sources/Keychain"
        ),
        .testTarget(
            name: "KeychainTests",
            dependencies: ["Keychain"],
            path: "Tests/KeychainTests"
        ),
        .target(
            name: "Analytics",
            path: "Sources/Analytics"
        ),
        .testTarget(
            name: "AnalyticsTests",
            dependencies: ["Analytics"],
            path: "Tests/AnalyticsTests"
        ),
        .target(
            name: "DI",
            path: "Sources/DI"
        ),
        .testTarget(
            name: "DITests",
            dependencies: ["DI", "ReactiveKit"],
            path: "Tests/DITests"
        ),
        .target(
            name: "CrashReporter",
            path: "Sources/CrashReporter"
        ),
        .testTarget(
            name: "CrashReporterTests",
            dependencies: ["CrashReporter"],
            path: "Tests/CrashReporterTests"
        ),
        .target(
            name: "AppState",
            path: "Sources/AppState"
        ),
        .testTarget(
            name: "AppStateTests",
            dependencies: ["AppState"],
            path: "Tests/AppStateTests"
        ),
        .target(
            name: "ResourceLoader",
            path: "Sources/ResourceLoader"
        ),
        .testTarget(
            name: "ResourceLoaderTests",
            dependencies: ["ResourceLoader"],
            path: "Tests/ResourceLoaderTests"
        ),
        .target(
            name: "ReactiveKit",
            path: "Sources/ReactiveKit"
        ),
        .testTarget(
            name: "ReactiveKitTests",
            dependencies: ["ReactiveKit"],
            path: "Tests/ReactiveKitTests"
        ),
        .target(
            name: "MessageBus",
            dependencies: ["ReactiveKit"],
            path: "Sources/MessageBus"
        ),
        .testTarget(
            name: "MessageBusTests",
            dependencies: ["MessageBus"],
            path: "Tests/MessageBusTests"
        ),
        .target(
            name: "AOPKit",
            path: "Sources/AOPKit"
        ),
        .testTarget(
            name: "AOPKitTests",
            dependencies: ["AOPKit"],
            path: "Tests/AOPKitTests"
        ),
        .target(
            name: "LaunchKit",
            path: "Sources/LaunchKit"
        ),
        .testTarget(
            name: "LaunchKitTests",
            dependencies: ["LaunchKit"],
            path: "Tests/LaunchKitTests"
        ),
        .target(
            name: "Localization",
            dependencies: ["ReactiveKit"],
            path: "Sources/Localization"
        ),
        .target(
            name: "StateMachine",
            dependencies: ["ReactiveKit"],
            path: "Sources/StateMachine"
        ),
        .testTarget(
            name: "StateMachineTests",
            dependencies: ["StateMachine", "ReactiveKit"],
            path: "Tests/StateMachineTests"
        ),
        .target(
            name: "SecurityKit",
            dependencies: ["Keychain", "Networking"],
            path: "Sources/SecurityKit"
        ),
        .testTarget(
            name: "SecurityKitTests",
            dependencies: ["SecurityKit", "Networking"],
            path: "Tests/SecurityKitTests"
        ),
        .target(
            name: "WebSocketKit",
            path: "Sources/WebSocketKit"
        ),
        .testTarget(
            name: "WebSocketKitTests",
            dependencies: ["WebSocketKit"],
            path: "Tests/WebSocketKitTests"
        ),
        .target(
            name: "ServiceRegistry",
            dependencies: []
        ),
        .target(
            name: "Permission",
            dependencies: []
        ),
        .testTarget(
            name: "ServiceRegistryTests",
            dependencies: ["ServiceRegistry"],
            path: "Tests/ServiceRegistryTests"
        ),
        .testTarget(
            name: "PermissionTests",
            dependencies: ["Permission"],
            path: "Tests/PermissionTests"
        )
    ]
)
