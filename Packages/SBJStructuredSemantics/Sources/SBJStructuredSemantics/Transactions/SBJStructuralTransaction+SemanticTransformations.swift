import SBJStructure

public enum SBJSemanticInsertDestination: Sendable, Equatable, Hashable {
    case ordinal(Int)
    case first, last

    func index(count: Int) throws -> Int {
        switch self {
        case .first: return 0
        case .last: return count
        case .ordinal(let ordinal):
            guard ordinal > 0, ordinal - 1 <= count else { throw SBJStructuralCollectionOperationError.invalidIndex }
            return ordinal - 1
        }
    }
}

/// Operations are applied in order to one detached candidate. Each address
/// refers to the state produced by preceding operations, not the original state.
public enum SBJSemanticTransformation: Sendable, Equatable {
    case write(path: SBJResolvedKeyPath, value: SBJSchemaValue)
    case remove(path: SBJResolvedKeyPath)
    case removeMember(collection: SBJResolvedKeyPath, member: SBJSemanticMemberReference)
    case insert(collection: SBJResolvedKeyPath, destination: SBJSemanticInsertDestination, value: SBJSchemaValue?)
    case move(collection: SBJResolvedKeyPath, member: SBJSemanticMemberReference, destination: SBJSemanticMoveDestination)
}

public extension SBJStructuralTransaction {
    /// One proposal, one validation and one commit for the entire ordered sequence.
    /// The operand budget is shared across the sequence; limit bounds each traversal
    /// and the operation count. Any failure discards the candidate.
    nonisolated(nonsending) func stageTransformations(_ operations: [SBJSemanticTransformation], expected: SBJStructuralDocumentRevision,
                              catalog: SBJStructuralSemanticCatalog, limit: Int,
                              valueBudget: SBJRuntimeEvidenceBudget,
                              authorizeOperation: @escaping () -> Bool = { true }) async throws -> SBJStructuralTransactionResult {
        try await stage(expected: expected, authorizeOperation: authorizeOperation) { candidate in
            guard !operations.isEmpty else { throw SBJPathFailure(path: nil, reason: .invalidPath) }
            guard operations.count <= max(1, limit) else {
                throw SBJPathFailure(path: nil, reason: .resourceLimit)
            }
            var budget = valueBudget
            var result = candidate
            for operation in operations {
                result = try applySemantic(operation, to: result, catalog: catalog, limit: limit, budget: &budget)
            }
            return result
        }
    }

    private func applySemantic(_ operation: SBJSemanticTransformation, to candidate: Root,
                               catalog: SBJStructuralSemanticCatalog, limit: Int, budget: inout SBJRuntimeEvidenceBudget) throws -> Root {
        switch operation {
        case .write(let path, let value):
            let navigation = SBJPathNavigation(catalog: catalog, source: .snapshot(candidate), limit: limit)
            guard ObjectIdentifier(catalog.rootType) == ObjectIdentifier(type(of: candidate)) else {
                throw SBJPathFailure(path: path, reason: .invalidPath)
            }
            let node: SBJPathNavigation.Node
            do throws(SBJPathFailure.Reason) { node = try navigation.locate(path) }
            catch { throw SBJPathFailure(path: path, reason: error) }
            guard node.enumCase == nil, let occurrence = node.occurrence else {
                throw SBJPathFailure(path: path, reason: .unsupportedOperation)
            }
            guard occurrence.isWritable, let location = occurrence.locationPath else {
                throw SBJPathFailure(path: path, reason: .unauthorized)
            }
            do { _ = try value.bounded(using: &budget) }
            catch { throw SBJPathFailure(path: path, reason: .resourceLimit) }
            guard let replacement = value.swiftOperand(as: type(of: occurrence.value)) else {
                throw SBJPathFailure(path: path, reason: .invalidValue(expectedType: node.declaration.nomenclature?.semanticType ?? node.declaration.primaryName))
            }
            return try SBJStructuralMutation.replacing(candidate, at: location[...], with: replacement)
        case .removeMember(let path, let member):
            return try applyOwnership(path: path, to: candidate, catalog: catalog, limit: limit) { navigation, node, _ in
                let location = try semanticMemberLocation(navigation, node: node, member: member, path: path)
                return .removeElement(atLocation: location)
            }
        case .remove(let path):
            return try applyOwnership(path: path, to: candidate, catalog: catalog, limit: limit) { _, node, _ in
                switch node.declaration.kind {
                case .optional: return .clearOptional
                case .array, .set, .dictionary: return .clear
                default: throw SBJPathFailure(path: path, reason: .unsupportedOperation)
                }
            }
        case .insert(let path, let destination, let value):
            return try applyOwnership(path: path, to: candidate, catalog: catalog, limit: limit) { _, node, occurrence in
                guard node.declaration.kind == .array,
                      case .array(let elementType)? = SBJStructuralType.container(of: type(of: occurrence.value)),
                      let count = occurrence.collectionCount else {
                    throw SBJPathFailure(path: path, reason: .unsupportedOperation)
                }
                let index = try destination.index(count: count)
                let operand: Any?
                if let value {
                    do { _ = try value.bounded(using: &budget) }
                    catch { throw SBJPathFailure(path: path, reason: .resourceLimit) }
                    operand = value.swiftOperand(as: elementType)
                } else {
                    operand = (occurrence.value as? any SBJStructuralCollectionNode)?.sbjCreateCollectionElement()
                }
                guard let operand else {
                    throw SBJPathFailure(path: path, reason: .invalidValue(expectedType: SBJStructuralType.primaryName(of: elementType)))
                }
                return .insert(operand, at: index)
            }
        case .move(let path, let member, let destination):
            return try applyOwnership(path: path, to: candidate, catalog: catalog, limit: limit) { navigation, node, occurrence in
                guard node.declaration.kind == .array, let count = occurrence.collectionCount else {
                    throw SBJPathFailure(path: path, reason: .unsupportedOperation)
                }
                let location = try semanticMemberLocation(navigation, node: node, member: member, path: path)
                guard location.hasPrefix("index:"), let current = Int(location.dropFirst("index:".count)) else {
                    throw SBJPathFailure(path: path, reason: .unsupportedOperation)
                }
                return .moveElement(atLocation: location, to: try destination.index(from: current, count: count))
            }
        }
    }

    private func applyOwnership(path: SBJResolvedKeyPath, to candidate: Root,
                                catalog: SBJStructuralSemanticCatalog, limit: Int,
                                operation: (SBJPathNavigation, SBJPathNavigation.Node, SBJStructuralSemanticOccurrence) throws -> SBJStructuralCollectionOperation) throws -> Root {
        guard ObjectIdentifier(catalog.rootType) == ObjectIdentifier(type(of: candidate)) else {
            throw SBJPathFailure(path: path, reason: .invalidPath)
        }
        let navigation = SBJPathNavigation(catalog: catalog, source: .snapshot(candidate), limit: limit)
        let node: SBJPathNavigation.Node
        do throws(SBJPathFailure.Reason) { node = try navigation.locate(path) }
        catch { throw SBJPathFailure(path: path, reason: error) }
        guard node.enumCase == nil, !node.declaration.isAtomic, let occurrence = node.occurrence else {
            throw SBJPathFailure(path: path, reason: .unsupportedOperation)
        }
        guard occurrence.isWritable, let location = occurrence.locationPath else {
            throw SBJPathFailure(path: path, reason: .unauthorized)
        }
        let intent = try operation(navigation, node, occurrence)
        guard node.supportedOwnershipOperations.contains(intent.kind) else {
            throw SBJPathFailure(path: path, reason: .unsupportedOperation)
        }
        let replacement = try SBJStructuralCollectionMutation.applying(intent, to: occurrence.value)
        return try SBJStructuralMutation.replacing(candidate, at: location[...], with: replacement)
    }

    private func semanticMemberLocation(_ navigation: SBJPathNavigation, node: SBJPathNavigation.Node,
                                        member: SBJSemanticMemberReference, path: SBJResolvedKeyPath) throws -> String {
        let selected: SBJPathNavigation.Node
        do throws(SBJPathFailure.Reason) { selected = try navigation.locateMember(of: node, member: member) }
        catch { throw SBJPathFailure(path: path, reason: error) }
        guard let occurrence = selected.occurrence,
              let parent = node.occurrence?.locationPath, let child = occurrence.locationPath,
              child.count == parent.count + 1, child.starts(with: parent), let location = child.last else {
            throw SBJPathFailure(path: path, reason: .unsupportedOperation)
        }
        return location
    }
}
