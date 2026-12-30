import Foundation
import SBJStructure

public struct SBJSemanticProspectiveProposal {
    public let id: UUID
    public let path: SBJResolvedKeyPath
    public let value: SBJSchemaValue
    public let basedOn: SBJStructuralDocumentRevision
}

public enum SBJSemanticProspectiveResult {
    case awaitingReview(SBJSemanticProspectiveProposal)
    case applied(UUID)
    case rejected(UUID)
}

/// Live single-property assignment. All calls and model access must share the
/// serialized isolation domain required by SBJProspectiveTransaction.
/// Revision must cover owner replacement and relevant business state.
public final class SBJSemanticProspectiveTransaction {
    private let snapshot: () -> Any
    private let catalog: SBJStructuralSemanticCatalog
    private let limit: Int
    private let revision: () -> SBJStructuralDocumentRevision?
    private let authorize: (SBJSemanticProspectiveProposal) -> SBJStructuralMutationAuthorization
    private var pending: ((UUID, SBJStructuralReviewDecision) throws -> SBJSemanticProspectiveResult)?
    private var pendingID: UUID?
    private var busy = false
    private typealias OperandDispatch = (SBJSemanticProspectiveTransaction, SBJPathNavigation.Node, SBJPathNavigation, SBJResolvedKeyPath, SBJSchemaValue, SBJStructuralDocumentRevision) throws -> SBJSemanticProspectiveResult
    private var operandDispatch: [ObjectIdentifier: OperandDispatch] = [:]

    public init(snapshot: @escaping () -> Any, catalog: SBJStructuralSemanticCatalog,
                limit: Int, revision: @escaping () -> SBJStructuralDocumentRevision?,
                authorize: @escaping (SBJSemanticProspectiveProposal) -> SBJStructuralMutationAuthorization = { _ in .review }) {
        self.snapshot = snapshot
        self.catalog = catalog
        self.limit = limit
        self.revision = revision
        self.authorize = authorize
        registerScalar(Bool.self)
        registerScalar(String.self)
        registerScalar(Int.self)
        registerScalar(Int8.self)
        registerScalar(Int16.self)
        registerScalar(Int32.self)
        registerScalar(Int64.self)
        registerScalar(UInt.self)
        registerScalar(UInt8.self)
        registerScalar(UInt16.self)
        registerScalar(UInt32.self)
        registerScalar(UInt64.self)
        registerScalar(Double.self)
        registerScalar(Float.self)
        registerScalar(Decimal.self)
        registerScalar(Date.self)
        registerScalar(URL.self)
        registerScalar(UUID.self)
        registerScalar(Data.self)
    }

    /// A single optional layer has the same declared scalar operand and can
    /// explicitly receive null. Resolve the actual Optional metatype, not a
    /// guessed wrapped value or the runtime presence of feedback.
    private func registerScalar<Value: Sendable>(_ type: Value.Type) {
        registerOperand(type)
        registerOperand(Optional<Value>.self)
    }

    /// Register a stable value operand type for dynamic schema assignment.
    /// Swift cannot discover Sendable conformance from an erased metatype.
    /// String scalars provide a discoverable Sendable contract. Register other
    /// domain values during configuration, in the same isolation domain.
    public func registerOperand<Value: Sendable>(_ type: Value.Type) {
        operandDispatch[ObjectIdentifier(type)] = { transaction, node, navigation, path, schema, expected in
            try transaction.stageResolved(node, navigation: navigation, path: path,
                value: schema, valueType: type, expected: expected)
        }
    }

    public func stageWrite(path: SBJResolvedKeyPath, value: SBJSchemaValue,
        expected: SBJStructuralDocumentRevision,
        valueBudget: SBJRuntimeEvidenceBudget) throws -> SBJSemanticProspectiveResult {
        try withResolvedWrite(path: path, value: value, expected: expected, valueBudget: valueBudget) { node, navigation in
            let type = node.declaration.projectedValueType
            let identity = ObjectIdentifier(type)
            // The exact admitted destination supplies the Sendable metatype.
            // No domain registration or inspection of live values is needed.
            if self.operandDispatch[identity] == nil {
                let scalarType: Any.Type
                if case .optional(let wrapped)? = SBJStructuralType.container(of: type) { scalarType = wrapped }
                else { scalarType = type }
                if let scalar = scalarType as? any SBJStructuralStringScalar.Type {
                    self.registerScalar(scalar)
                }
            }
            guard let dispatch = self.operandDispatch[identity] else {
                throw SBJPathFailure(path: path, reason: .unsupportedOperation)
            }
            return try dispatch(self, node, navigation, path, value, expected)
        }
    }

    public func stageWrite<Value: Sendable>(path: SBJResolvedKeyPath, value: SBJSchemaValue,
        valueType: Value.Type, expected: SBJStructuralDocumentRevision,
        valueBudget: SBJRuntimeEvidenceBudget) throws -> SBJSemanticProspectiveResult {
        try withResolvedWrite(path: path, value: value, expected: expected, valueBudget: valueBudget) { node, navigation in
            try self.stageResolved(node, navigation: navigation, path: path,
                value: value, valueType: valueType, expected: expected)
        }
    }

    private func withResolvedWrite(path: SBJResolvedKeyPath, value: SBJSchemaValue,
        expected: SBJStructuralDocumentRevision, valueBudget: SBJRuntimeEvidenceBudget,
        action: (SBJPathNavigation.Node, SBJPathNavigation) throws -> SBJSemanticProspectiveResult) throws -> SBJSemanticProspectiveResult {
        guard !busy, pending == nil else { throw SBJStructuralTransactionError.busy }
        busy = true
        defer { busy = false }
        let actual = revision()
        guard actual == expected else {
            throw SBJStructuralTransactionError.staleRevision(expected: expected, actual: actual)
        }
        let root = snapshot()
        guard ObjectIdentifier(type(of: root)) == ObjectIdentifier(catalog.rootType) else {
            throw SBJPathFailure(path: path, reason: .invalidPath)
        }
        let navigation = SBJPathNavigation(catalog: catalog, source: .snapshot(root), limit: limit)
        let node = try locate(path, in: navigation)
        guard node.enumCase == nil, node.occurrence != nil else {
            throw SBJPathFailure(path: path, reason: .unsupportedOperation)
        }
        var budget = valueBudget
        do { _ = try value.bounded(using: &budget) }
        catch { throw SBJPathFailure(path: path, reason: .resourceLimit) }
        return try action(node, navigation)
    }

    private func stageResolved<Value: Sendable>(_ node: SBJPathNavigation.Node,
        navigation: SBJPathNavigation, path: SBJResolvedKeyPath, value: SBJSchemaValue,
        valueType: Value.Type, expected: SBJStructuralDocumentRevision) throws -> SBJSemanticProspectiveResult {
        guard let occurrence = node.occurrence else {
            throw SBJPathFailure(path: path, reason: .unsupportedOperation)
        }
        guard ObjectIdentifier(node.declaration.projectedValueType) == ObjectIdentifier(valueType),
              let operand = value.swiftOperand(as: valueType) as? Value else {
            throw SBJPathFailure(path: path, reason: .invalidValue(expectedType: String(describing: node.declaration.projectedValueType)))
        }
        if node.declaration.propertyOverlay != nil {
            guard node.declaration.supportsProjectedAssignment,
                  let owner = occurrence.value as? any SBJStructuralPropertyOverlay & SBJProspectiveInvariantCheckable else {
                throw SBJPathFailure(path: path, reason: .unauthorized)
            }
            return try stageOverlay(owner, path: path, schema: value, operand: operand, expected: expected)
        }
        guard let name = node.declaration.sourceName, !path.components.isEmpty else {
            throw SBJPathFailure(path: path, reason: .unsupportedOperation)
        }
        guard node.declaration.supportsProjectedAssignment, occurrence.locationPath != nil else {
            throw SBJPathFailure(path: path, reason: .unauthorized)
        }
        let parentPath = SBJResolvedKeyPath(components: Array(path.components.dropLast()))
        let parent = try locate(parentPath, in: navigation)
        guard let owner = parent.occurrence?.value as? any SBJProspectiveInvariantCheckable else {
            throw SBJPathFailure(path: path, reason: .unsupportedOperation)
        }
        return try stageProperty(owner, name: name, path: path, schema: value, operand: operand, expected: expected)
    }

    public func resolve(_ id: UUID, decision: SBJStructuralReviewDecision) throws -> SBJSemanticProspectiveResult {
        guard !busy else { throw SBJStructuralTransactionError.busy }
        guard pendingID == id, let action = pending else { throw SBJStructuralTransactionError.unknownProposal }
        busy = true
        defer { busy = false; pending = nil; pendingID = nil }
        return try action(id, decision)
    }

    private func locate(_ path: SBJResolvedKeyPath, in navigation: SBJPathNavigation) throws -> SBJPathNavigation.Node {
        do throws(SBJPathFailure.Reason) { return try navigation.locate(path) }
        catch { throw SBJPathFailure(path: path, reason: error) }
    }

    private func stageOverlay<Owner: SBJStructuralPropertyOverlay & SBJProspectiveInvariantCheckable, Value: Sendable>(
        _ owner: Owner, path: SBJResolvedKeyPath, schema: SBJSchemaValue, operand: Value,
        expected: SBJStructuralDocumentRevision) throws -> SBJSemanticProspectiveResult {
        let transaction = try Owner.propertyOverlay.transaction(owner: owner, valueType: Value.self,
            revision: revision, authorize: policy(path: path, schema: schema))
        return try stage(transaction, path: path, schema: schema, operand: operand, expected: expected)
    }

    private func stageProperty<Owner: SBJProspectiveInvariantCheckable, Value: Sendable>(
        _ owner: Owner, name: String, path: SBJResolvedKeyPath, schema: SBJSchemaValue, operand: Value,
        expected: SBJStructuralDocumentRevision) throws -> SBJSemanticProspectiveResult {
        guard let metadata = Owner.sbjProperties.first(where: { $0.sourceName == name }),
              metadata.assignment == .referenceWritable,
              let key = metadata.keyPath as? ReferenceWritableKeyPath<Owner, Value> else {
            throw SBJPathFailure(path: path, reason: .unauthorized)
        }
        let transaction = SBJProspectiveTransaction(owner: owner, property: key,
            revision: revision, authorize: policy(path: path, schema: schema))
        return try stage(transaction, path: path, schema: schema, operand: operand, expected: expected)
    }

    private func policy<Owner: AnyObject, Value>(path: SBJResolvedKeyPath, schema: SBJSchemaValue)
        -> (SBJProspectiveProposal<Owner, Value>) -> SBJStructuralMutationAuthorization {
        let authorize = self.authorize
        return { authorize(.init(id: $0.id, path: path, value: schema, basedOn: $0.basedOn)) }
    }

    private func stage<Owner: SBJProspectiveInvariantCheckable, Value: Sendable>(
        _ transaction: SBJProspectiveTransaction<Owner, Value>, path: SBJResolvedKeyPath,
        schema: SBJSchemaValue, operand: Value, expected: SBJStructuralDocumentRevision) throws -> SBJSemanticProspectiveResult {
        let result = try transaction.stage(operand, expected: expected)
        if case .awaitingReview(let proposal) = result {
            pendingID = proposal.id
            pending = { id, decision in
                Self.project(try transaction.resolve(id, decision: decision), path: path, schema: schema)
            }
        }
        return Self.project(result, path: path, schema: schema)
    }

    private static func project<Owner: AnyObject, Value>(_ result: SBJProspectiveResult<Owner, Value>,
        path: SBJResolvedKeyPath, schema: SBJSchemaValue) -> SBJSemanticProspectiveResult {
        switch result {
        case .awaitingReview(let proposal):
            return .awaitingReview(.init(id: proposal.id, path: path, value: schema, basedOn: proposal.basedOn))
        case .applied(let id): return .applied(id)
        case .rejected(let id): return .rejected(id)
        }
    }
}
