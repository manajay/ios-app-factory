import Foundation

/// App-managed sandbox locations exposed by the file system module.
public enum SandboxDirectory: String, Sendable {
    case documents
    case caches
    case applicationSupport
    case temporary

    func defaultURL(fileManager: FileManager) -> URL {
        switch self {
        case .documents:
            return fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
        case .caches:
            return fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
        case .applicationSupport:
            return fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
        case .temporary:
            return fileManager.temporaryDirectory
        }
    }
}

/// File system failures specific to sandbox path handling.
public enum FileSystemError: Error, Equatable {
    case invalidPath(String)
}

/// Mockable file operations and sandbox path helpers.
public protocol FileSystem {
    func url(for directory: SandboxDirectory, appending path: String?) throws -> URL
    func data(at url: URL) throws -> Data
    func write(_ data: Data, to url: URL, options: Data.WritingOptions) throws
    func createDirectory(at url: URL, withIntermediateDirectories: Bool) throws
    func removeItem(at url: URL) throws
    func fileExists(at url: URL) -> Bool
    func contentsOfDirectory(at url: URL) throws -> [URL]
}

public extension FileSystem {
    func readData(at url: URL) throws -> Data {
        try data(at: url)
    }

    func readString(at url: URL, encoding: String.Encoding = .utf8) throws -> String {
        let data = try data(at: url)
        guard let string = String(data: data, encoding: encoding) else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        return string
    }

    func write(
        _ data: Data,
        to url: URL,
        options: Data.WritingOptions = .atomic
    ) throws {
        try write(data, to: url, options: options)
    }

    func write(
        _ string: String,
        to url: URL,
        encoding: String.Encoding = .utf8,
        options: Data.WritingOptions = .atomic
    ) throws {
        guard let data = string.data(using: encoding) else {
            throw CocoaError(.fileWriteInapplicableStringEncoding)
        }
        try write(data, to: url, options: options)
    }

    func createDirectory(
        at url: URL,
        withIntermediateDirectories: Bool = true
    ) throws {
        try createDirectory(at: url, withIntermediateDirectories: withIntermediateDirectories)
    }

    @discardableResult
    func createDirectory(
        _ path: String,
        in directory: SandboxDirectory
    ) throws -> URL {
        let url = try url(for: directory, appending: path)
        try createDirectory(at: url)
        return url
    }

    @discardableResult
    func write(
        _ data: Data,
        to path: String,
        in directory: SandboxDirectory,
        options: Data.WritingOptions = .atomic
    ) throws -> URL {
        let url = try url(for: directory, appending: path)
        try createDirectory(at: url.deletingLastPathComponent())
        try write(data, to: url, options: options)
        return url
    }

    @discardableResult
    func write(
        _ string: String,
        to path: String,
        in directory: SandboxDirectory,
        encoding: String.Encoding = .utf8,
        options: Data.WritingOptions = .atomic
    ) throws -> URL {
        guard let data = string.data(using: encoding) else {
            throw CocoaError(.fileWriteInapplicableStringEncoding)
        }
        return try write(data, to: path, in: directory, options: options)
    }

    func readData(at path: String, in directory: SandboxDirectory) throws -> Data {
        try readData(at: url(for: directory, appending: path))
    }

    func readString(
        at path: String,
        in directory: SandboxDirectory,
        encoding: String.Encoding = .utf8
    ) throws -> String {
        try readString(at: url(for: directory, appending: path), encoding: encoding)
    }

    func removeItem(at path: String, in directory: SandboxDirectory) throws {
        try removeItem(at: url(for: directory, appending: path))
    }

    func fileExists(at path: String, in directory: SandboxDirectory) throws -> Bool {
        fileExists(at: try url(for: directory, appending: path))
    }
}

/// `FileManager`-backed implementation. The directory provider is injectable
/// for tests and for app containers with custom sandbox layouts.
public final class DefaultFileSystem: FileSystem {
    private let fileManager: FileManager
    private let directoryProvider: (SandboxDirectory) -> URL

    public init(
        fileManager: FileManager = .default,
        directoryProvider: ((SandboxDirectory) -> URL)? = nil
    ) {
        self.fileManager = fileManager
        self.directoryProvider = directoryProvider ?? { directory in
            directory.defaultURL(fileManager: fileManager)
        }
    }

    public func url(for directory: SandboxDirectory, appending path: String? = nil) throws -> URL {
        let base = directoryProvider(directory).standardizedFileURL
        let requestedPath = path ?? ""
        guard !requestedPath.hasPrefix("/") else {
            throw FileSystemError.invalidPath(requestedPath)
        }

        let destination = requestedPath.isEmpty
            ? base
            : base.appendingPathComponent(requestedPath).standardizedFileURL

        // Validate both lexical and symlink-resolved paths so `..` and links
        // cannot silently escape the selected sandbox directory.
        let resolvedBase = base.resolvingSymlinksInPath().path
        let resolvedDestination = destination.resolvingSymlinksInPath().path
        guard isContained(resolvedDestination, in: resolvedBase) else {
            throw FileSystemError.invalidPath(requestedPath)
        }
        return destination
    }

    public func data(at url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    public func write(_ data: Data, to url: URL, options: Data.WritingOptions) throws {
        try data.write(to: url, options: options)
    }

    public func createDirectory(at url: URL, withIntermediateDirectories: Bool) throws {
        try fileManager.createDirectory(
            at: url,
            withIntermediateDirectories: withIntermediateDirectories
        )
    }

    public func removeItem(at url: URL) throws {
        try fileManager.removeItem(at: url)
    }

    public func fileExists(at url: URL) -> Bool {
        fileManager.fileExists(atPath: url.path)
    }

    public func contentsOfDirectory(at url: URL) throws -> [URL] {
        try fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ).map { child in
            // Preserve the caller's path representation (for example `/var`
            // instead of `/private/var`) while enumerating the real directory.
            url.appendingPathComponent(child.lastPathComponent)
        }
    }

    private func isContained(_ path: String, in base: String) -> Bool {
        if path == base { return true }
        if base == "/" { return path.hasPrefix("/") }
        return path.hasPrefix(base.hasSuffix("/") ? base : base + "/")
    }
}

public typealias LocalFileSystem = DefaultFileSystem
public typealias FileManagerFileSystem = DefaultFileSystem
