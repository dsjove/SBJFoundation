import SBJStructuredSemantics
enum SBJSelectionRequest: Sendable {
    case enumerate(SBJInstanceAddress, page: SBJSchemaPageRequest)
    case resolve(SBJStructuralSelection, page: SBJSchemaPageRequest)
    case revalidate(SBJResolvedReference)
    case history([SBJResolvedReference], page: SBJSchemaPageRequest)
}

struct SBJRuntimeMember: Sendable {
    let address: SBJInstanceAddress
    let identity: String
    let title: String?
    let ordinal: Int?
    let dictionaryKey: SBJSchemaValue?
}

struct SBJMemberPage: Sendable {
    let collection: SBJInstanceAddress
    let members: SBJSchemaPage<SBJRuntimeMember>
    let unaddressableCount: Int
}

struct SBJMemberRequirement: Sendable {
    enum Action: Sendable { case insert, replace }
    let action: Action
    let declaration: SBJDeclarationAddress
    let stepIndex: Int
    let available: SBJMemberPage
}

enum SBJSelectionResult: Sendable {
    case members(SBJMemberPage)
    case resolved(SBJSchemaPage<SBJResolvedReference>)
    case memberRequired(SBJMemberRequirement)
    case revalidated(SBJResolvedReference)
    case history(SBJSchemaPage<SBJResolvedReference>, expired: Int)
}
