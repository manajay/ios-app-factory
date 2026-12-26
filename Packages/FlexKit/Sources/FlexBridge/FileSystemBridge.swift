import Foundation
import JavaScriptCore
import FlexRuntime

/// Errors that can occur during file system operations.
public enum FileSystemBridgeError: Error, Sendable {
    case invalidPath(String)
    case fileNotFound(String)
    case readFailed(String)
    case writeFailed(String)
    case permissionDenied(String)
}

/// Bridge API for file system operations.
///
/// Provides JavaScript-callable methods for reading, writing, and listing files.
///
/// TypeScript interface:
/// ```typescript
/// interface FileSystemAPI {
///   readFile(path: string): Promise<string>;
///   writeFile(path: string, data: string): Promise<void>;
///   listDir(path: string): Promise<string[]>;
/// }
/// ```
public final class FileSystemBridge: @unchecked Sendable {
    /// The base directory for file operations.
    private let baseDirectory: URL

    /// The file manager used for operations.
    private let fileManager: FileManager

    /// Creates a new FileSystemBridge.
    ///
    /// - Parameters:
    ///   - baseDirectory: The base directory for file operations. Defaults to the documents directory.
    ///   - fileManager: The file manager to use. Defaults to `.default`.
    public init(
        baseDirectory: URL? = nil,
        fileManager: FileManager = .default
    ) {
        self.fileManager = fileManager
        if let baseDirectory = baseDirectory {
            self.baseDirectory = baseDirectory
        } else {
            self.baseDirectory = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
        }
    }

    /// Creates a new FileSystemBridge with a temporary directory (useful for testing).
    ///
    /// - Returns: A new FileSystemBridge instance.
    public static func temporary() -> FileSystemBridge {
        return FileSystemBridge(baseDirectory: FileManager.default.temporaryDirectory)
    }

    /// Reads the contents of a file as a string.
    ///
    /// - Parameter path: The relative path to the file.
    /// - Returns: The file contents as a string.
    public func readFile(path: String) async throws -> String {
        let url = try resolvePath(path)
        guard fileManager.fileExists(atPath: url.path) else {
            throw FileSystemBridgeError.fileNotFound(path)
        }
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            throw FileSystemBridgeError.readFailed(error.localizedDescription)
        }
    }

    /// Writes a string to a file.
    ///
    /// - Parameters:
    ///   - path: The relative path to the file.
    ///   - data: The string data to write.
    public func writeFile(path: String, data: String) async throws {
        let url = try resolvePath(path)

        // Create parent directory if needed
        let parentDir = url.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: parentDir.path) {
            do {
                try fileManager.createDirectory(at: parentDir, withIntermediateDirectories: true)
            } catch {
                throw FileSystemBridgeError.writeFailed("Failed to create directory: \(error.localizedDescription)")
            }
        }

        do {
            try data.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            throw FileSystemBridgeError.writeFailed(error.localizedDescription)
        }
    }

    /// Lists the contents of a directory.
    ///
    /// - Parameter path: The relative path to the directory.
    /// - Returns: An array of file/directory names.
    public func listDir(path: String) async throws -> [String] {
        let url = try resolvePath(path)
        guard fileManager.fileExists(atPath: url.path) else {
            throw FileSystemBridgeError.fileNotFound(path)
        }
        do {
            return try fileManager.contentsOfDirectory(atPath: url.path)
        } catch {
            throw FileSystemBridgeError.readFailed(error.localizedDescription)
        }
    }

    /// Checks if a file or directory exists.
    ///
    /// - Parameter path: The relative path to check.
    /// - Returns: True if the path exists.
    public func exists(path: String) async throws -> Bool {
        let url = try resolvePath(path)
        return fileManager.fileExists(atPath: url.path)
    }

    /// Deletes a file or directory.
    ///
    /// - Parameter path: The relative path to delete.
    public func delete(path: String) async throws {
        let url = try resolvePath(path)
        guard fileManager.fileExists(atPath: url.path) else {
            throw FileSystemBridgeError.fileNotFound(path)
        }
        do {
            try fileManager.removeItem(at: url)
        } catch {
            throw FileSystemBridgeError.writeFailed(error.localizedDescription)
        }
    }

    /// Registers the FileSystem bridge with the FlexRuntime.
    ///
    /// - Parameter runtime: The FlexRuntime to register with.
    public func register(with runtime: FlexRuntime) {
        // FlexKit.FileSystem.readFile(path)
        runtime.register(at: "FlexKit.FileSystem.readFile") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let path = args[0] as? String ?? ""

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        let content = try await self.readFile(path: path)
                        resolve(content)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }

        // FlexKit.FileSystem.writeFile(path, data)
        runtime.register(at: "FlexKit.FileSystem.writeFile") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let path = args[0] as? String ?? ""
            let data = args[1] as? String ?? ""

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        try await self.writeFile(path: path, data: data)
                        resolve(nil)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }

        // FlexKit.FileSystem.listDir(path)
        runtime.register(at: "FlexKit.FileSystem.listDir") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let path = args[0] as? String ?? ""

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        let files = try await self.listDir(path: path)
                        resolve(files)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }

        // FlexKit.FileSystem.exists(path)
        runtime.register(at: "FlexKit.FileSystem.exists") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let path = args[0] as? String ?? ""

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        let exists = try await self.exists(path: path)
                        resolve(exists)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }

        // FlexKit.FileSystem.delete(path)
        runtime.register(at: "FlexKit.FileSystem.delete") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let path = args[0] as? String ?? ""

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        try await self.delete(path: path)
                        resolve(nil)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }
    }

    // MARK: - Private

    private func resolvePath(_ path: String) throws -> URL {
        // Prevent path traversal attacks
        guard !path.hasPrefix("/") else {
            throw FileSystemBridgeError.invalidPath("Absolute paths not allowed: \(path)")
        }
        guard !path.contains("..") else {
            throw FileSystemBridgeError.invalidPath("Path traversal not allowed: \(path)")
        }

        return baseDirectory.appendingPathComponent(path)
    }

    private func createPromise(
        in context: JSContext,
        executor: @escaping (@escaping (Any?) -> Void, @escaping (String) -> Void) -> Void
    ) -> JSValue {
        let promiseConstructor = context.objectForKeyedSubscript("Promise")
        let executorBlock: @convention(block) (JSValue, JSValue) -> Void = { resolve, reject in
            executor(
                { value in
                    if let value = value {
                        _ = resolve.call(withArguments: [JSValue.from(value, in: context)])
                    } else {
                        _ = resolve.call(withArguments: [JSValue(nullIn: context)])
                    }
                },
                { error in
                    _ = reject.call(withArguments: [JSValue(object: error, in: context)])
                }
            )
        }
        return promiseConstructor?.construct(withArguments: [executorBlock]) ?? JSValue(nullIn: context)
    }
}
