import Foundation

/// Bound on structural value traversal and evidence size.
public struct SBJRuntimeEvidenceBudget {
    private var nodes: Int
    private var bytes: Int
    public internal(set) var exhausted = false

    public init(nodes: Int, bytes: Int) {
        self.nodes = nodes
        self.bytes = bytes
    }

    public mutating func consume(nodes: Int, bytes: Int) -> Bool {
        guard !exhausted, nodes >= 0, bytes >= 0, nodes <= self.nodes, bytes <= self.bytes else {
            exhausted = true
            return false
        }
        self.nodes -= nodes
        self.bytes -= bytes
        return true
    }
}


public extension SBJSchemaValue {
    /// Account for typed evidence or operands before recursive conversion.
    func bounded(using budget: inout SBJRuntimeEvidenceBudget) throws -> Self? {
        try account(using: &budget, depth: 0)
        return self
    }

    private func account(using budget: inout SBJRuntimeEvidenceBudget, depth: Int) throws {
        guard depth <= 64, budget.consume(nodes: 1, bytes: 0) else { throw SBJSemanticValueError.resourceLimit }
        func bytes(_ count: Int) throws {
            guard budget.consume(nodes: 0, bytes: count) else { throw SBJSemanticValueError.resourceLimit }
        }
        switch self {
        case .text(let value): try bytes(value.utf8.count)
        case .data(let value): try bytes(value.count)
        case .url(let value): try bytes(value.absoluteString.utf8.count)
        case .measurement(_, let unit): try bytes(unit.utf8.count)
        case .array(let elements):
            for element in elements { try element.account(using: &budget, depth: depth + 1) }
        case .object(let fields):
            for (key, value) in fields {
                try bytes(key.utf8.count)
                try value.account(using: &budget, depth: depth + 1)
            }
        case .dictionary(let entries):
            for entry in entries {
                try entry.key.account(using: &budget, depth: depth + 1)
                try entry.value.account(using: &budget, depth: depth + 1)
            }
        case .enumeration(let name, let payload):
            try bytes(name.utf8.count)
            for (key, value) in payload {
                try bytes(key.utf8.count)
                try value.account(using: &budget, depth: depth + 1)
            }
        default: break
        }
    }
}
