# Typed values

`SBJSchemaValue` represents supported scalar and structured values, including precision-preserving signed, unsigned and decimal numbers, literal dictionary keys, enumeration payloads and measurements. Conversion uses structural access and explicit typed operands, not evaluation of generated source. `SBJRuntimeEvidenceBudget` bounds value conversion; exhaustion throws `SBJSemanticValueError.resourceLimit` rather than returning a partial value. Runtime absence is distinct from typed null.

Path description, read evidence, failure and grouped resolution records are transport-neutral. Application authorization and persistence belong to the host. The optional structural transaction coordinator enforces authorization and verifies commit; the [semantic assignment adapter](SemanticTransactions.md) supplies the typed transformation. Serialization belongs to callers. The present value conversion supports full bounded composite values; collection-specific name-only disclosure and insertion/removal policies are not yet a contract of this package.

## Scoped interaction reads

`SBJStructuralSemanticOccurrence.read(declaration:scope:options:budget:)` provides a deterministic summary and typed evidence. The default `.atomic` scope reads an atomic declaration in full, or projects immediate atomic fields of a compound structure and summarizes its other possessions. Collections disclose their count rather than recursively reading members. Unsupported atomic fields are identified separately from possessions. `.structural` explicitly requests full bounded projection. Existing `SBJSchemaValue.read` remains a full projection for compatibility. The caller supplies the declaration corresponding to the occurrence. AI summarization and transport adaptation remain outside this package.

Generic structured atomic values participate in full projection; existing specialized scalar and measurement adapters remain for compatibility. Construction of immutable compound operands is not changed by this delivery.
