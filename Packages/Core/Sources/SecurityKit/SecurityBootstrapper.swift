import Foundation

/// Orchestrates security initialization in strict dependency order.
///
/// Inspired by Signal iOS's `AppSetup` continuation chain:
/// Keychain → Transfer cleanup → DB key fetch → DB open → Schema migration → Service construction
///
/// Usage:
/// ```swift
/// let bootstrapper = SecurityBootstrapper()
/// bootstrapper.addStep("Keychain") { keychain in
///     // Initialize keychain
/// }
/// bootstrapper.addStep("Database") { db in
///     // Initialize encrypted database
/// }
/// bootstrapper.start()
/// ```
public final class SecurityBootstrapper {

    // MARK: - Types

    /// A single initialization step.
    public struct Step {
        public let name: String
        public let body: () throws -> Void
        public let dependsOn: [String]

        public init(name: String, dependsOn: [String] = [], body: @escaping () throws -> Void) {
            self.name = name
            self.dependsOn = dependsOn
            self.body = body
        }
    }

    public enum BootstrapError: Error, Equatable {
        case stepFailed(String, String)
        case dependencyNotFound(String, String)
        case circularDependency(String)
        case alreadyStarted
    }

    // MARK: - Properties

    private var steps: [Step] = []
    private var _isStarted = false
    private var _isComplete = false

    /// ReadyFlag for tracking completion.
    public let readyFlag = ReadyFlag(name: "SecurityBootstrapper")

    /// Whether bootstrapping has started.
    public var isStarted: Bool { _isStarted }

    /// Whether bootstrapping is complete.
    public var isComplete: Bool { _isComplete }

    /// Names of completed steps.
    public private(set) var completedSteps: [String] = []

    /// Names of failed steps.
    public private(set) var failedSteps: [(name: String, error: Error)] = []

    // MARK: - Initialization

    public init() {}

    // MARK: - Registration

    /// Add an initialization step.
    ///
    /// - Parameters:
    ///   - name: Step name (must be unique).
    ///   - dependsOn: Names of steps that must complete before this one.
    ///   - body: The initialization work.
    public func addStep(_ name: String, dependsOn: [String] = [], body: @escaping () throws -> Void) {
        steps.append(Step(name: name, dependsOn: dependsOn, body: body))
    }

    // MARK: - Execution

    /// Execute all steps in dependency order.
    ///
    /// Steps are executed synchronously on the calling thread.
    /// The `readyFlag` is set when all steps complete.
    public func start() throws {
        guard !_isStarted else { throw BootstrapError.alreadyStarted }
        _isStarted = true

        let ordered = try topologicalSort()

        for step in ordered {
            do {
                try step.body()
                completedSteps.append(step.name)
            } catch {
                failedSteps.append((name: step.name, error: error))
                throw BootstrapError.stepFailed(step.name, "\(error)")
            }
        }

        _isComplete = true
        readyFlag.set()
    }

    /// Execute steps asynchronously.
    public func startAsync(completion: @escaping (Result<Void, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try self.start()
                DispatchQueue.main.async { completion(.success(())) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    // MARK: - Topological Sort

    private func topologicalSort() throws -> [Step] {
        let stepMap = Dictionary(uniqueKeysWithValues: steps.map { ($0.name, $0) })

        // Verify all dependencies exist
        for step in steps {
            for dep in step.dependsOn {
                guard stepMap[dep] != nil else {
                    throw BootstrapError.dependencyNotFound(step.name, dep)
                }
            }
        }

        // Kahn's algorithm
        var inDegree: [String: Int] = [:]
        var adjacency: [String: [String]] = [:]

        for step in steps {
            inDegree[step.name] = step.dependsOn.count
            for dep in step.dependsOn {
                adjacency[dep, default: []].append(step.name)
            }
        }

        var queue = inDegree.filter { $0.value == 0 }.map { $0.key }
        var result: [Step] = []

        while let name = queue.first {
            queue.removeFirst()
            guard let step = stepMap[name] else { continue }
            result.append(step)

            for neighbor in adjacency[name] ?? [] {
                inDegree[neighbor]! -= 1
                if inDegree[neighbor] == 0 {
                    queue.append(neighbor)
                }
            }
        }

        guard result.count == steps.count else {
            // Find a step involved in the cycle
            let remaining = steps.filter { step in !result.contains(where: { $0.name == step.name }) }
            let cycleName = remaining.first?.name ?? "unknown"
            throw BootstrapError.circularDependency(cycleName)
        }

        return result
    }
}
