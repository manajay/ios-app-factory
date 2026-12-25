import Foundation

/// Controls when CocoaLumberjack archives and deletes log files.
public struct LogRotationConfiguration {
    /// Approximate byte threshold that triggers a roll. Zero disables size rolling.
    public var maximumFileSize: UInt64
    /// Number of archived files retained by the default file manager.
    public var maximumNumberOfFiles: UInt
    /// Time interval after which the active file is rolled. Zero disables time rolling.
    public var rollingFrequency: TimeInterval

    public init(
        maximumFileSize: UInt64 = 2 * 1024 * 1024,
        maximumNumberOfFiles: UInt = 7,
        rollingFrequency: TimeInterval = 24 * 60 * 60
    ) {
        self.maximumFileSize = maximumFileSize
        self.maximumNumberOfFiles = maximumNumberOfFiles
        self.rollingFrequency = rollingFrequency
    }
}

/// Configuration for a file-backed logger.
public struct LoggingConfiguration {
    public var directory: URL
    public var defaultModule: String?
    public var minimumLevel: LogLevel
    public var rotation: LogRotationConfiguration
    public var consoleOutput: Bool

    public init(
        directory: URL? = nil,
        defaultModule: String? = "App",
        minimumLevel: LogLevel = .debug,
        rotation: LogRotationConfiguration = LogRotationConfiguration(),
        consoleOutput: Bool = true
    ) {
        self.directory = directory ?? Self.defaultDirectory()
        self.defaultModule = defaultModule
        self.minimumLevel = minimumLevel
        self.rotation = rotation
        self.consoleOutput = consoleOutput
    }

    /// Uses `<Caches>/Logs/AppFactory`, avoiding backup of volatile diagnostic logs.
    public static func defaultDirectory() -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("Logs", isDirectory: true)
            .appendingPathComponent("AppFactory", isDirectory: true)
    }
}
