import SBJStructuredSemantics
import SBJStructure

/// Pagination is a structural argument, independent of provider budgets.
struct SBJSchemaPageRequest: Sendable {
    let offset: Int
    let limit: Int
}

struct SBJSchemaPage<Element: Sendable>: Sendable {
    let elements: [Element]
    let offset: Int
    let total: Int?
    let continuation: Continuation

    enum Continuation: Sendable {
        case complete
        case next(offset: Int)
        case truncated
    }
}

/// Inspection concerns can be combined in one exchange. None imply a runtime read.
enum SBJDeclarationFacet: Hashable, Sendable {
    case structure, nomenclature, constraints, operations, relationships
}

struct SBJDeclarationInspection: Sendable {
    let address: SBJDeclarationAddress
    let facets: Set<SBJDeclarationFacet>
}

enum SBJDiscoveryRequest: Sendable {
    case roots(SBJSchemaPageRequest)
    case inspect(SBJDeclarationInspection)
    case children(SBJDeclarationAddress, page: SBJSchemaPageRequest)
    case descendants(SBJDeclarationAddress, page: SBJSchemaPageRequest)
    case match(SBJPartialDeclarationPath, page: SBJSchemaPageRequest)
}

/// Reuse the authoritative static catalog metadata; do not recreate reflection.
/// Facets identify what was requested, while the bridge will project and encode
/// only the selected metadata. The raw declaration never contains a live value.
struct SBJDeclarationRecord: Sendable {
    let id: SBJDeclarationID
    let declaration: SBJStructuralSemanticDeclaration
    let methods: [SBJStructuralSemanticMethod]
    let facets: Set<SBJDeclarationFacet>
    let relationships: [SBJDeclaredRelationship]
    /// Nil means not supplied; an empty set means known to support none.
    let valueOperations: Set<SBJValueOperationKind>?
    let collectionOperations: Set<SBJCollectionOperationKind>?
}

/// Relationships must be declared by the domain, not inferred from names.
struct SBJDeclaredRelationship: Sendable {
    enum Kind: Sendable { case containment, declaredReference(String) }
    let kind: Kind
    let target: SBJDeclarationAddress
}

struct SBJDeclarationMatch: Sendable {
    let declaration: SBJDeclarationRecord
    let primaryPath: [String]
    let score: Double
}

enum SBJDiscoveryResult: Sendable {
    case declarations(SBJSchemaPage<SBJDeclarationRecord>)
    case inspection(SBJDeclarationRecord)
    case matches(SBJSchemaPage<SBJDeclarationMatch>, unrecognizedComponents: [String])
}
