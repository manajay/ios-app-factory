import Foundation

/// A priority queue for preload tasks.
///
/// Tasks are ordered by priority (highest first), then by creation time (earliest first).
public final class PreloadPriorityQueue: @unchecked Sendable {

    private var heap: [PreloadTask] = []
    private let lock = NSLock()

    public init() {}

    /// Number of tasks in the queue.
    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return heap.count
    }

    /// Whether the queue is empty.
    public var isEmpty: Bool {
        lock.lock()
        defer { lock.unlock() }
        return heap.isEmpty
    }

    /// All tasks in priority order (highest priority first).
    public var allTasks: [PreloadTask] {
        lock.lock()
        defer { lock.unlock() }
        return heap.sorted()
    }

    /// Add a task to the queue.
    public func enqueue(_ task: PreloadTask) {
        lock.lock()
        heap.append(task)
        siftUp(from: heap.count - 1)
        lock.unlock()
    }

    /// Remove and return the highest priority task.
    public func dequeue() -> PreloadTask? {
        lock.lock()
        defer { lock.unlock() }

        guard !heap.isEmpty else { return nil }

        if heap.count == 1 {
            return heap.removeLast()
        }

        let first = heap[0]
        heap[0] = heap.removeLast()
        siftDown(from: 0)
        return first
    }

    /// Peek at the highest priority task without removing it.
    public func peek() -> PreloadTask? {
        lock.lock()
        defer { lock.unlock() }
        return heap.first
    }

    /// Remove a specific task by ID.
    public func remove(id: String) -> PreloadTask? {
        lock.lock()
        defer { lock.unlock() }

        guard let index = heap.firstIndex(where: { $0.id == id }) else {
            return nil
        }

        let task = heap[index]
        heap.remove(at: index)

        // Rebuild heap
        if index < heap.count {
            siftDown(from: index)
            siftUp(from: index)
        }

        return task
    }

    /// Check if a task with the given ID exists.
    public func contains(id: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return heap.contains { $0.id == id }
    }

    /// Clear all tasks.
    public func clear() {
        lock.lock()
        heap.removeAll()
        lock.unlock()
    }

    /// Get tasks with a specific priority.
    public func tasks(withPriority priority: PreloadPriority) -> [PreloadTask] {
        lock.lock()
        defer { lock.unlock() }
        return heap.filter { $0.priority == priority }
    }

    // MARK: - Heap Operations

    private func siftUp(from index: Int) {
        var childIndex = index
        var parentIndex = (childIndex - 1) / 2

        while childIndex > 0 && heap[childIndex] < heap[parentIndex] {
            heap.swapAt(childIndex, parentIndex)
            childIndex = parentIndex
            parentIndex = (childIndex - 1) / 2
        }
    }

    private func siftDown(from index: Int) {
        var parentIndex = index

        while true {
            let leftChildIndex = 2 * parentIndex + 1
            let rightChildIndex = 2 * parentIndex + 2
            var highestPriorityIndex = parentIndex

            if leftChildIndex < heap.count && heap[leftChildIndex] < heap[highestPriorityIndex] {
                highestPriorityIndex = leftChildIndex
            }

            if rightChildIndex < heap.count && heap[rightChildIndex] < heap[highestPriorityIndex] {
                highestPriorityIndex = rightChildIndex
            }

            if highestPriorityIndex == parentIndex {
                break
            }

            heap.swapAt(parentIndex, highestPriorityIndex)
            parentIndex = highestPriorityIndex
        }
    }
}
