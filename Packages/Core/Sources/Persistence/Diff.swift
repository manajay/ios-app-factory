import Foundation

// MARK: - DiffOperation

/// A single operation in a diff between two arrays.
public enum DiffOperation<Old, New> {
    /// Element was removed at this index in the old array.
    case delete(Old)
    /// Element was inserted at this index in the new array.
    case insert(New)
    /// Element existed in both (at old index → new index).
    case keep(Old, New)
}

// MARK: - DiffResult

/// The result of diffing two arrays — all operations needed to transform old into new.
public struct DiffResult<Old, New> {
    public let operations: [DiffOperation<Old, New>]

    /// Indices of elements to delete (in old array order).
    public var deletions: [(index: Int, element: Old)] {
        var result: [(Int, Old)] = []
        var idx = 0
        for op in operations {
            switch op {
            case .delete(let old):
                result.append((idx, old))
            case .keep:
                idx += 1
            case .insert:
                break
            }
        }
        return result
    }

    /// Elements to insert (with target indices in the new array).
    public var insertions: [(index: Int, element: New)] {
        var result: [(Int, New)] = []
        var newIdx = 0
        for op in operations {
            switch op {
            case .insert(let new):
                result.append((newIdx, new))
                newIdx += 1
            case .keep:
                newIdx += 1
            case .delete:
                break
            }
        }
        return result
    }

    /// Whether the arrays are identical.
    public var hasChanges: Bool {
        operations.contains { op in
            switch op {
            case .keep: return false
            default: return true
            }
        }
    }
}

// MARK: - diff(against:)

extension Array where Element: Equatable {

    /// Compute the diff between this array and a new array.
    /// Uses a Longest Common Subsequence (LCS) algorithm.
    ///
    /// Time complexity: O(n × m). Fine for lists up to ~1000 items.
    ///
    /// ```swift
    /// let old = [1, 2, 3, 4]
    /// let new = [1, 3, 4, 5]
    /// let diff = old.diff(against: new)
    /// // deletions: [(1, 2)] — remove element at index 1
    /// // insertions: [(3, 5)] — insert 5 at index 3
    /// ```
    public func diff(against new: [Element]) -> DiffResult<Element, Element> {
        let lcs = computeLCS(self, new)
        return buildDiff(from: self, to: new, lcs: lcs)
    }
}

// MARK: - LCS (Longest Common Subsequence)

/// Compute the LCS of two arrays using dynamic programming.
/// Returns the indices (old, new) of matching elements.
private func computeLCS<T: Equatable>(_ a: [T], _ b: [T]) -> [(oldIndex: Int, newIndex: Int)] {
    let m = a.count
    let n = b.count

    guard m > 0 && n > 0 else { return [] }

    // Build DP table
    var dp = Array(
        repeating: Array(repeating: 0, count: n + 1),
        count: m + 1
    )

    for i in 1...m {
        for j in 1...n {
            if a[i - 1] == b[j - 1] {
                dp[i][j] = dp[i - 1][j - 1] + 1
            } else {
                dp[i][j] = max(dp[i - 1][j], dp[i][j - 1])
            }
        }
    }

    // Backtrack to find the actual subsequence
    var result: [(Int, Int)] = []
    var i = m
    var j = n

    while i > 0 && j > 0 {
        if a[i - 1] == b[j - 1] {
            result.append((i - 1, j - 1))
            i -= 1
            j -= 1
        } else if dp[i - 1][j] >= dp[i][j - 1] {
            i -= 1
        } else {
            j -= 1
        }
    }

    return result.reversed()
}

/// Build a DiffResult from the LCS matching indices.
private func buildDiff<T: Equatable>(
    from old: [T],
    to new: [T],
    lcs: [(oldIndex: Int, newIndex: Int)]
) -> DiffResult<T, T> {
    var operations: [DiffOperation<T, T>] = []
    var oldIdx = 0
    var newIdx = 0

    for (matchOld, matchNew) in lcs {
        // Elements deleted from old before this match
        while oldIdx < matchOld {
            operations.append(.delete(old[oldIdx]))
            oldIdx += 1
        }
        // Elements inserted in new before this match
        while newIdx < matchNew {
            operations.append(.insert(new[newIdx]))
            newIdx += 1
        }
        // Matched element
        operations.append(.keep(old[oldIdx], new[newIdx]))
        oldIdx += 1
        newIdx += 1
    }

    // Remaining deletions
    while oldIdx < old.count {
        operations.append(.delete(old[oldIdx]))
        oldIdx += 1
    }
    // Remaining insertions
    while newIdx < new.count {
        operations.append(.insert(new[newIdx]))
        newIdx += 1
    }

    return DiffResult(operations: operations)
}

// MARK: - Convenience

extension Array where Element: Equatable {

    /// Quick check: has anything changed compared to another array?
    public func hasChanged(from other: [Element]) -> Bool {
        self != other
    }
}
