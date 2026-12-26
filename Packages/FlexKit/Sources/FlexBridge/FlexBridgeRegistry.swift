import Foundation
import FlexRuntime
import FlexRenderer

#if canImport(UIKit)
import UIKit
#endif

/// Registry for all FlexBridge APIs.
///
/// Provides a convenient way to register all bridges with the FlexRuntime at once.
///
/// Usage:
/// ```swift
/// let registry = FlexBridgeRegistry(runtime: FlexRuntime.shared)
/// try registry.registerAll()
/// ```
public final class FlexBridgeRegistry: @unchecked Sendable {
    /// The FlexRuntime to register bridges with.
    private let runtime: FlexRuntime

    /// The database bridge.
    public private(set) var database: DatabaseBridge?

    /// The network bridge.
    public private(set) var network: NetworkBridge?

    /// The file system bridge.
    public private(set) var fileSystem: FileSystemBridge?

    /// The system bridge.
    public private(set) var system: SystemBridge?

    /// The UI bridge.
    public private(set) var ui: UIBridge?

    /// The render bridge (Phase 3B).
    public private(set) var render: RenderBridge?

    /// Creates a new FlexBridgeRegistry.
    ///
    /// - Parameter runtime: The FlexRuntime to register bridges with.
    public init(runtime: FlexRuntime) {
        self.runtime = runtime
    }

    /// Registers all bridges with default configurations.
    ///
    /// - Throws: An error if any bridge fails to initialize.
    public func registerAll() throws {
        try registerDatabase()
        try registerNetwork()
        try registerFileSystem()
        try registerSystem()
        try registerUI()
        try registerRender()
    }

    /// Registers the database bridge.
    ///
    /// - Parameter path: Optional path for the database file. Defaults to in-memory.
    /// - Throws: An error if the database cannot be opened.
    public func registerDatabase(path: String? = nil) throws {
        let bridge: DatabaseBridge
        if let path = path {
            bridge = try DatabaseBridge(path: path)
        } else {
            bridge = try DatabaseBridge.inMemory()
        }
        bridge.register(with: runtime)
        self.database = bridge
    }

    /// Registers the network bridge.
    public func registerNetwork() throws {
        let bridge = NetworkBridge()
        bridge.register(with: runtime)
        self.network = bridge
    }

    /// Registers the file system bridge.
    ///
    /// - Parameter baseDirectory: Optional base directory. Defaults to documents.
    public func registerFileSystem(baseDirectory: URL? = nil) throws {
        let bridge = FileSystemBridge(baseDirectory: baseDirectory)
        bridge.register(with: runtime)
        self.fileSystem = bridge
    }

    /// Registers the system bridge.
    public func registerSystem() throws {
        let bridge = SystemBridge()
        bridge.register(with: runtime)
        self.system = bridge
    }

    /// Registers the UI bridge.
    #if canImport(UIKit)
    ///
    /// - Parameter viewController: Optional view controller for presenting UI.
    public func registerUI(viewController: UIViewController? = nil) throws {
        let bridge = UIBridge(viewController: viewController)
        bridge.register(with: runtime)
        self.ui = bridge
    }

    /// Sets the view controller for the UI bridge.
    ///
    /// - Parameter viewController: The view controller.
    public func setViewController(_ viewController: UIViewController?) {
        ui?.setViewController(viewController)
    }
    #else
    public func registerUI() throws {
        let bridge = UIBridge()
        bridge.register(with: runtime)
        self.ui = bridge
    }
    #endif

    /// Registers the render bridge (Phase 3B).
    public func registerRender() throws {
        let bridge = RenderBridge()
        bridge.register(with: runtime)
        self.render = bridge
    }
}
