struct SBJReadRequest: Sendable {
    let selection: SBJStructuralSelection
    let projection: SBJReadProjection
    let page: SBJSchemaPageRequest
}

enum SBJReadProjection: Sendable {
    case value
    case description
    case count
    case presence
    case children
    /// Paths relative to each selected declaration/instance.
    case properties([SBJDeclarationPath])
}

enum SBJRuntimeState: Sendable {
    case unset, inactive, missing, empty
}

enum SBJReadContent: Sendable {
    case value(SBJSchemaValue)
    case description(SBJSchemaValue)
    case count(Int)
    case presence(Bool)
    case children(SBJSchemaPage<SBJReadChild>)
    case state(SBJRuntimeState)
    case unavailable
}

enum SBJReadChild: Sendable {
    case field(SBJDeclarationAddress, title: String)
    case member(SBJRuntimeMember)
}

struct SBJReadEvidence: Sendable {
    let address: SBJInstanceAddress
    let title: String
    let content: SBJReadContent
    let state: SBJRuntimeState?
    let collectionCount: Int?
    let isWritable: Bool
}
