import SBJStructure

public extension SBJStructuralTransaction {
    /// Stage one exact semantic assignment against the specified document revision.
    /// Resolve the literal path inside the detached candidate, not against a cached
    /// location or an approximate resolution result. Review and commit remain the
    /// responsibility of this structural coordinator.
    /// The caller must supply the revision at which the address was selected.
    nonisolated(nonsending) func stageWrite(path: SBJResolvedKeyPath, value: SBJSchemaValue,
                    expected: SBJStructuralDocumentRevision,
                    catalog: SBJStructuralSemanticCatalog, limit: Int,
                    valueBudget: SBJRuntimeEvidenceBudget,
                    authorizeOperation: @escaping () -> Bool = { true }) async throws -> SBJStructuralTransactionResult {
        try await stageTransformations([.write(path: path, value: value)], expected: expected,
                                 catalog: catalog, limit: limit, valueBudget: valueBudget,
                                 authorizeOperation: authorizeOperation)
    }
}
