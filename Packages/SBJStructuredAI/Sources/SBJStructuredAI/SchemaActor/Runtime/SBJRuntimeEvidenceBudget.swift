/// Structural evidence bound, not an encoded size or provider token estimate.
struct SBJRuntimeEvidenceBudget {
    private var nodes: Int
    private var bytes: Int
    var exhausted = false

    init(nodes: Int, bytes: Int) {
        self.nodes = nodes
        self.bytes = bytes
    }

    mutating func consume(nodes: Int, bytes: Int) -> Bool {
        guard !exhausted, nodes >= 0, bytes >= 0, nodes <= self.nodes, bytes <= self.bytes else {
            exhausted = true
            return false
        }
        self.nodes -= nodes
        self.bytes -= bytes
        return true
    }
}


extension SBJSchemaValue {
    /// Account for typed description evidence, including supplementary text.
    func bounded(using budget: inout SBJRuntimeEvidenceBudget) throws -> Self? {
        guard budget.consume(nodes: 1, bytes: 0) else { throw SBJSchemaFailure.resourceLimit }
        switch self {
        case .text(let value):
            guard budget.consume(nodes: 0, bytes: value.utf8.count) else { throw SBJSchemaFailure.resourceLimit }
        case .array(let elements):
            for element in elements { _ = try element.bounded(using: &budget) }
        case .object(let fields):
            for (key, value) in fields {
                guard budget.consume(nodes: 0, bytes: key.utf8.count) else { throw SBJSchemaFailure.resourceLimit }
                _ = try value.bounded(using: &budget)
            }
        default: break // description currently contains only strings, arrays and objects
        }
        return self
    }
}
