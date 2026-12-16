import SBJStructure

/// A literal member title and an ordinal are distinct semantic references.
public enum SBJSemanticMemberReference: Sendable, Equatable, Hashable {
    case key(String)
    case ordinal(Int)
}

/// Destinations describe the final position in the same ordered possession.
public enum SBJSemanticMoveDestination: Sendable, Equatable, Hashable {
    case ordinal(Int)
    case up, down, first, last

    /// Convert human one-based positions to the structural engine's zero-based index.
    func index(from current: Int, count: Int) throws -> Int {
        guard current >= 0, current < count else { throw SBJStructuralCollectionOperationError.invalidIndex }
        switch self {
        case .ordinal(let ordinal):
            guard ordinal > 0, ordinal <= count else { throw SBJStructuralCollectionOperationError.invalidIndex }
            return ordinal - 1
        case .up: return max(0, current - 1)
        case .down: return min(count - 1, current + 1)
        case .first: return 0
        case .last: return count - 1
        }
    }
}

public extension SBJStructuralTransaction {
    /// Remove one member of an array, set or dictionary, selected in the detached snapshot.
    nonisolated(nonsending) func stageRemove(collection path: SBJResolvedKeyPath, member: SBJSemanticMemberReference,
                     expected: SBJStructuralDocumentRevision, catalog: SBJStructuralSemanticCatalog,
                     limit: Int, authorizeOperation: @escaping () -> Bool = { true }) async throws -> SBJStructuralTransactionResult {
        try await stageTransformations([.removeMember(collection: path, member: member)], expected: expected,
                                 catalog: catalog, limit: limit, valueBudget: .init(nodes: 0, bytes: 0),
                                 authorizeOperation: authorizeOperation)
    }

    /// Clear an optional or all members of a collection. The possession itself remains declared.
    nonisolated(nonsending) func stageRemove(path: SBJResolvedKeyPath, expected: SBJStructuralDocumentRevision,
                     catalog: SBJStructuralSemanticCatalog, limit: Int,
                     authorizeOperation: @escaping () -> Bool = { true }) async throws -> SBJStructuralTransactionResult {
        try await stageTransformations([.remove(path: path)], expected: expected,
                                 catalog: catalog, limit: limit, valueBudget: .init(nodes: 0, bytes: 0),
                                 authorizeOperation: authorizeOperation)
    }

    /// Insert a typed value into an ordered possession. Nil requests the declared element factory.
    /// The insertion ordinal is one-based, including count + 1 (append).
    nonisolated(nonsending) func stageInsert(collection path: SBJResolvedKeyPath, ordinal: Int, value: SBJSchemaValue?,
                     expected: SBJStructuralDocumentRevision, catalog: SBJStructuralSemanticCatalog,
                     limit: Int, valueBudget: SBJRuntimeEvidenceBudget,
                     authorizeOperation: @escaping () -> Bool = { true }) async throws -> SBJStructuralTransactionResult {
        try await stageInsert(collection: path, destination: .ordinal(ordinal), value: value, expected: expected,
                        catalog: catalog, limit: limit, valueBudget: valueBudget, authorizeOperation: authorizeOperation)
    }

    /// Reorder an existing member without changing its ownership or reconstructing its value.
    nonisolated(nonsending) func stageMove(collection path: SBJResolvedKeyPath, member: SBJSemanticMemberReference,
                   destination: SBJSemanticMoveDestination, expected: SBJStructuralDocumentRevision,
                   catalog: SBJStructuralSemanticCatalog, limit: Int,
                   authorizeOperation: @escaping () -> Bool = { true }) async throws -> SBJStructuralTransactionResult {
        try await stageTransformations([.move(collection: path, member: member, destination: destination)], expected: expected,
                                 catalog: catalog, limit: limit, valueBudget: .init(nodes: 0, bytes: 0),
                                 authorizeOperation: authorizeOperation)
    }

    /// Insert at a position or append without first reading cardinality.
    nonisolated(nonsending) func stageInsert(collection path: SBJResolvedKeyPath, destination: SBJSemanticInsertDestination,
                     value: SBJSchemaValue?, expected: SBJStructuralDocumentRevision,
                     catalog: SBJStructuralSemanticCatalog, limit: Int, valueBudget: SBJRuntimeEvidenceBudget,
                     authorizeOperation: @escaping () -> Bool = { true }) async throws -> SBJStructuralTransactionResult {
        try await stageTransformations([.insert(collection: path, destination: destination, value: value)],
                                 expected: expected, catalog: catalog, limit: limit, valueBudget: valueBudget,
                                 authorizeOperation: authorizeOperation)
    }
}
