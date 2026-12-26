import Foundation
import FlexRenderer

/// Represents the difference between two versions of a FlexKitIR tree.
///
/// An `IRDiff` captures which nodes were added, removed, or updated so that
/// the renderer can apply an incremental update instead of re-rendering the
/// entire tree.
public struct IRDiff: Sendable, Equatable {
    /// Nodes that were added (not present in the old IR).
    public let added: [NodeDescriptor]

    /// Identifiers of nodes that were removed.
    public let removed: [String]

    /// Nodes whose contents changed, keyed by node identifier.
    public let updated: [String: NodeDescriptor]

    /// Creates a new `IRDiff`.
    public init(
        added: [NodeDescriptor] = [],
        removed: [String] = [],
        updated: [String: NodeDescriptor] = [:]
    ) {
        self.added = added
        self.removed = removed
        self.updated = updated
    }

    /// Whether the diff contains any changes.
    public var isEmpty: Bool {
        added.isEmpty && removed.isEmpty && updated.isEmpty
    }
}

/// Computes the diff between two `FlexKitIR` trees.
public struct IRDiffer {
    /// Computes a diff between `old` and `new`.
    ///
    /// The algorithm walks both trees in parallel, assigning synthetic node
    /// identifiers based on depth-first position when the IR does not provide
    /// explicit ids. Nodes at the same position that differ are reported as
    /// updated; nodes only present in `new` are added; nodes only in `old` are
    /// removed.
    public static func diff(old: FlexKitIR, new: FlexKitIR) -> IRDiff {
        var added: [NodeDescriptor] = []
        var removed: [String] = []
        var updated: [String: NodeDescriptor] = [:]

        let oldNodes = flatten(node: old.root, prefix: "root")
        let newNodes = flatten(node: new.root, prefix: "root")

        let oldKeys = Set(oldNodes.keys)
        let newKeys = Set(newNodes.keys)

        // Removed
        for key in oldKeys.subtracting(newKeys) {
            removed.append(key)
        }

        // Added
        for key in newKeys.subtracting(oldKeys) {
            if let node = newNodes[key] {
                added.append(node)
            }
        }

        // Updated
        for key in oldKeys.intersection(newKeys) {
            if let oldNode = oldNodes[key], let newNode = newNodes[key], oldNode != newNode {
                updated[key] = newNode
            }
        }

        return IRDiff(added: added, removed: removed, updated: updated)
    }

    /// Flattens a node tree into a dictionary keyed by synthetic path ids.
    private static func flatten(node: NodeDescriptor, prefix: String) -> [String: NodeDescriptor] {
        var result: [String: NodeDescriptor] = [prefix: node]
        for (index, child) in node.children.enumerated() {
            let childPrefix = "\(prefix).\(index)"
            switch child {
            case .node(let childNode):
                result.merge(flatten(node: childNode, prefix: childPrefix)) { _, new in new }
            case .text:
                break
            }
        }
        return result
    }
}
