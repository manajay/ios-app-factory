import Foundation
import JavaScriptCore

/// Errors that can occur during FlexRuntime operations.
public enum FlexRuntimeError: Error, Sendable {
    /// The script failed to evaluate.
    case scriptError(String)
    /// A JavaScript exception was thrown.
    case jsException(String)
    /// The requested path was not found.
    case notFound(String)
    /// The runtime is not started.
    case notStarted
}

/// A block type for JavaScript-callable functions.
public typealias JSBlock = @convention(block) ([Any]?) -> Any?

/// A lightweight wrapper around JavaScriptCore that provides a safe,
/// async-friendly interface for evaluating JavaScript and bridging Swift APIs.
///
/// Usage:
/// ```swift
/// let runtime = FlexRuntime.shared
/// runtime.start()
/// let value = try runtime.evaluate(script: "1 + 1")
/// print(value.toInt32()) // 2
/// ```
public final class FlexRuntime: @unchecked Sendable {
    /// Shared singleton instance.
    public static let shared = FlexRuntime()

    /// The underlying JSContext.
    private let context: JSContext

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// Whether the runtime has been started.
    private var isStarted = false

    /// Creates a new FlexRuntime instance.
    public init() {
        self.context = JSContext()!
        setupExceptionHandler()
        setupConsole()
    }

    /// Starts the runtime and installs the FlexKit global namespace.
    public func start() {
        lock.lock()
        defer { lock.unlock() }

        guard !isStarted else { return }

        // Create the FlexKit global namespace
        let flexKit = JSValue(newObjectIn: context)
        context.setObject(flexKit, forKeyedSubscript: "FlexKit" as NSString)

        isStarted = true
    }

    /// Evaluates a JavaScript script and returns the result.
    ///
    /// - Parameter script: The JavaScript code to evaluate.
    /// - Returns: The JSValue result of the evaluation.
    /// - Throws: `FlexRuntimeError` if the script fails.
    public func evaluate(script: String) throws -> JSValue {
        lock.lock()
        defer { lock.unlock() }

        guard isStarted else {
            throw FlexRuntimeError.notStarted
        }

        let value = context.evaluateScript(script)

        // Check for JavaScript exceptions
        if let exception = context.exception {
            context.exception = nil
            throw FlexRuntimeError.jsException(exception.toString())
        }

        guard let result = value else {
            throw FlexRuntimeError.scriptError("Script returned nil")
        }

        return result
    }

    /// Registers a Swift block as a JavaScript function.
    ///
    /// - Parameters:
    ///   - name: The name of the function in JavaScript.
    ///   - block: The Swift block to expose.
    public func register(name: String, block: @escaping @Sendable ([Any]?) -> Any?) {
        lock.lock()
        defer { lock.unlock() }

        let wrappedBlock: JSBlock = { args in
            block(args)
        }
        context.setObject(wrappedBlock, forKeyedSubscript: name as NSString)
    }

    /// Registers a Swift block at a nested path (e.g., "FlexKit.System.log").
    ///
    /// - Parameters:
    ///   - path: The dot-separated path (e.g., "FlexKit.System.log").
    ///   - block: The Swift block to expose.
    public func register(at path: String, block: @escaping @Sendable ([Any]?) -> Any?) {
        lock.lock()
        defer { lock.unlock() }

        let components = path.split(separator: ".").map(String.init)
        guard !components.isEmpty else { return }

        // Ensure parent objects exist
        var current = context.globalObject
        for i in 0..<(components.count - 1) {
            let key = components[i]
            if let child = current?.objectForKeyedSubscript(key), !child.isUndefined {
                current = child
            } else {
                let newObj = JSValue(newObjectIn: context)
                current?.setObject(newObj, forKeyedSubscript: key as NSString)
                current = newObj
            }
        }

        let wrappedBlock: JSBlock = { args in
            block(args)
        }
        current?.setObject(wrappedBlock, forKeyedSubscript: components.last! as NSString)
    }

    /// Gets a value at the specified JavaScript path.
    ///
    /// - Parameter path: The dot-separated path (e.g., "FlexKit.System").
    /// - Returns: The JSValue at the path, or nil if not found.
    public func get(path: String) -> JSValue? {
        lock.lock()
        defer { lock.unlock() }

        let components = path.split(separator: ".").map(String.init)
        var current: JSValue? = context.globalObject

        for key in components {
            guard let value = current?.objectForKeyedSubscript(key),
                  !value.isUndefined, !value.isNull else {
                return nil
            }
            current = value
        }

        return current
    }

    /// Sets a value at the specified JavaScript path.
    ///
    /// - Parameters:
    ///   - path: The dot-separated path.
    ///   - value: The value to set.
    public func set(path: String, value: Any) {
        lock.lock()
        defer { lock.unlock() }

        let components = path.split(separator: ".").map(String.init)
        guard !components.isEmpty else { return }

        // Ensure parent objects exist
        var current = context.globalObject
        for i in 0..<(components.count - 1) {
            let key = components[i]
            if let child = current?.objectForKeyedSubscript(key), !child.isUndefined {
                current = child
            } else {
                let newObj = JSValue(newObjectIn: context)
                current?.setObject(newObj, forKeyedSubscript: key as NSString)
                current = newObj
            }
        }

        context.setObject(value, forKeyedSubscript: components.last! as NSString)
    }

    /// Returns the underlying JSContext for advanced usage.
    public var jsContext: JSContext {
        return context
    }

    // MARK: - Private

    private func setupExceptionHandler() {
        context.exceptionHandler = { _, exception in
            // Log but don't crash - exceptions are captured via evaluate()
            #if DEBUG
            if let exception = exception {
                print("[FlexRuntime] JS Exception: \(exception.toString())")
            }
            #endif
        }
    }

    private func setupConsole() {
        // Install console.log, console.warn, console.error
        let console = JSValue(newObjectIn: context)

        let logBlock: @convention(block) (String) -> Void = { message in
            print("[JS] \(message)")
        }
        console?.setObject(logBlock, forKeyedSubscript: "log" as NSString)
        console?.setObject(logBlock, forKeyedSubscript: "info" as NSString)

        let warnBlock: @convention(block) (String) -> Void = { message in
            print("[JS WARN] \(message)")
        }
        console?.setObject(warnBlock, forKeyedSubscript: "warn" as NSString)

        let errorBlock: @convention(block) (String) -> Void = { message in
            print("[JS ERROR] \(message)")
        }
        console?.setObject(errorBlock, forKeyedSubscript: "error" as NSString)

        context.setObject(console, forKeyedSubscript: "console" as NSString)
    }
}
