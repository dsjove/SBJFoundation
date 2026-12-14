import SBJStructure

/// Canonical compile-time steps, including optional layers and enum payload ownership.
typealias SBJDeclarationPath = [SBJStructuralSemanticStep]

/// Compact references are issued by the Information Source, not invented by the model.
struct SBJDeclarationID: Hashable, Sendable {
    let namespace: String
    let ordinal: Int
}

enum SBJDeclarationAddress: Hashable, Sendable {
    case path(SBJDeclarationPath)
    case identifier(SBJDeclarationID)
}

/// Explicit incomplete structural components, never a human sentence.
struct SBJPartialDeclarationPath: Sendable {
    let components: [String]
}

struct SBJDocumentRevision: Hashable, Sendable {
    let documentID: String
    let revision: Int
}

/// The canonical identity path is not a mutable traversal location.
/// Positional addresses are only valid at their observed revision.
struct SBJInstanceAddress: Hashable, Sendable {
    let declaration: SBJDeclarationPath
    let identityPath: [String]
    let observedAt: SBJDocumentRevision
    let isPositional: Bool
}

/// Revalidation must prove continuity, not merely find a reused key.
struct SBJResolvedReference: Sendable {
    let address: SBJInstanceAddress
    let referenceID: String
}

/// Distinct cases prevent a literal key (including "*" or "0") from being
/// interpreted as a wildcard or an ordinal. Ordinals are zero-based.
enum SBJMemberSelector: Sendable {
    case identity(String)
    case title(String)
    case ordinal(Int)
    case dictionaryKey(SBJSchemaValue)
    /// Explicit literal comparison against a selected relative leaf path.
    case fieldEquals(SBJDeclarationPath, SBJSchemaValue)
    case fieldContains(SBJDeclarationPath, literal: String)
    case all
}

struct SBJMemberSelection: Sendable {
    /// Canonical declaration step index, not a display-path index.
    let stepIndex: Int
    let selector: SBJMemberSelector
}

enum SBJStructuralSelection: Sendable {
    case declaration(SBJDeclarationAddress, members: [SBJMemberSelection])
    case instances([SBJInstanceAddress])
    case references([SBJResolvedReference])
}
