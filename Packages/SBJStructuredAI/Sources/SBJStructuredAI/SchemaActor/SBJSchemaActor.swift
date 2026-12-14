import Foundation
import SBJStructure

/// Authoritative static Information Source. Only a metatype enters this boundary.
/// The same catalog namespace is used for discovery and initial projection.
struct SBJSchemaActor: Sendable {
    let catalog: SBJStructuralSemanticCatalog
    let namespace: String
    private let ordinals: [SBJDeclarationPath: Int]
    private let childOrdinals: [SBJDeclarationPath: [Int]]
    private let methodsByOwner: [SBJDeclarationPath: [SBJStructuralSemanticMethod]]

    init(type: Any.Type, options: SBJTraversalOptions, maximumDepth: Int) {
        let catalog = SBJStructuralSemanticCatalog(type: type, options: options, maximumDepth: maximumDepth)
        self.catalog = catalog
        namespace = UUID().uuidString
        let ordinals = Dictionary(uniqueKeysWithValues: catalog.declarations.enumerated().map { ($0.element.path, $0.offset) })
        self.ordinals = ordinals
        // Dictionary member slots have no standalone declaration. Link to the
        // nearest declared ancestor without changing any canonical path.
        var children: [SBJDeclarationPath: [Int]] = [:]
        for (ordinal, declaration) in catalog.declarations.enumerated() where !declaration.path.isEmpty {
            var parent = Array(declaration.path.dropLast())
            while !parent.isEmpty && ordinals[parent] == nil { parent.removeLast() }
            children[parent, default: []].append(ordinal)
        }
        childOrdinals = children
        methodsByOwner = Dictionary(grouping: catalog.methods, by: \.ownerPath)
    }

    func respond(to request: SBJSchemaRequest) -> SBJSchemaResponse {
        switch request {
        case .discovery(let discovery): discover(discovery)
        case .selection, .read, .execute: .failure(.unsupportedOperation)
        }
    }

    /// Internal static input to projection. No host or live document is present.
    var staticRecords: [SBJDeclarationRecord] {
        catalog.declarations.indices.map { record(at: $0, facets: Self.allFacets) }
    }

    private static let allFacets: Set<SBJDeclarationFacet> = [.structure, .nomenclature, .constraints, .operations, .relationships]
    private static let navigationFacets: Set<SBJDeclarationFacet> = [.structure, .nomenclature, .relationships]

    private func discover(_ request: SBJDiscoveryRequest) -> SBJSchemaResponse {
        switch request {
        case .roots(let page):
            let roots = childOrdinals[[]] ?? []
            // Scalar/atomic roots (and structures with no exposed fields) are
            // themselves discoverable. The empty path always denotes the root.
            let indices = roots.isEmpty ? Array(catalog.declarations.indices.prefix(1)) : roots
            return declarations(indices, page: page, truncated: catalog.declarations.first?.truncated == true)
        case .inspect(let inspection):
            guard let ordinal = ordinal(for: inspection.address) else { return missing(inspection.address) }
            guard !inspection.facets.isEmpty else { return .failure(.invalidSelection("At least one inspection facet is required.")) }
            return .discovery(.inspection(record(at: ordinal, facets: inspection.facets)))
        case .children(let address, let page):
            guard let ordinal = ordinal(for: address) else { return missing(address) }
            let declaration = catalog.declarations[ordinal]
            return declarations(childOrdinals[declaration.path] ?? [], page: page, truncated: declaration.truncated)
        case .descendants(let address, let page):
            guard let ordinal = ordinal(for: address) else { return missing(address) }
            let declaration = catalog.declarations[ordinal]
            let indices = catalog.descendants(of: declaration.path).compactMap { ordinals[$0.path] }
            let truncated = declaration.truncated || indices.contains { catalog.declarations[$0].truncated }
            return declarations(indices, page: page, truncated: truncated)
        case .match(let partial, let page):
            guard !partial.components.isEmpty, partial.components.allSatisfy({ !$0.isEmpty }) else {
                return .failure(.invalidSelection("A partial path requires nonempty explicit components."))
            }
            // Use the existing stable catalog ranking. Only explicit structural
            // keys participate; titles, aliases and human sentences do not.
            let ranked = catalog.ranked(limit: catalog.declarations.count) { declaration in
                partial.score(for: declaration.path) ?? .nan
            }.compactMap { item -> (ordinal: Int, score: Double)? in
                guard let ordinal = ordinals[item.declaration.path] else { return nil }
                return (ordinal, item.score)
            }
            guard let result = paginated(ranked, request: page, truncated: catalog.declarations.contains(where: \.truncated), transform: { item in
                SBJDeclarationMatch(declaration: record(at: item.ordinal, facets: Self.navigationFacets), score: item.score)
            }) else { return .failure(.invalidPagination(page)) }
            return .discovery(.matches(result))
        }
    }

    private func ordinal(for address: SBJDeclarationAddress) -> Int? {
        switch address {
        case .path(let path): ordinals[path]
        case .identifier(let id): id.namespace == namespace && catalog.declarations.indices.contains(id.ordinal) ? id.ordinal : nil
        }
    }

    func declarationPath(for address: SBJDeclarationAddress) -> SBJDeclarationPath? {
        ordinal(for: address).map { catalog.declarations[$0].path }
    }

    private func missing(_ address: SBJDeclarationAddress) -> SBJSchemaResponse {
        // A path below a known truncated branch is not proven absent. Do not
        // silently substitute its ancestor or misreport the omitted declaration.
        if case .path(let path) = address,
           catalog.declarations.contains(where: { $0.truncated && path.starts(with: $0.path) }) {
            return .failure(.resourceLimit)
        }
        return .failure(.unknownDeclaration(address))
    }

    private func record(at ordinal: Int, facets: Set<SBJDeclarationFacet>) -> SBJDeclarationRecord {
        let declaration = catalog.declarations[ordinal]
        let includeOperations = facets.contains(.operations)
        // Existing SBJStructure value/collection operation capability APIs
        // require a live value. Never instantiate one for static discovery.
        let valueOperations: Set<SBJValueOperationKind>? = includeOperations &&
            (!declaration.isWritable || !(declaration.declaredType is any SBJStructuralValueNode.Type)) ? [] : nil
        let collectionOperations: Set<SBJCollectionOperationKind>? = includeOperations &&
            (!declaration.isWritable || !(declaration.declaredType is any SBJStructuralCollectionNode.Type)) ? [] : nil
        let relationships: [SBJDeclaredRelationship] = facets.contains(.relationships) ?
            (childOrdinals[declaration.path] ?? []).map {
                .init(kind: .containment, target: .identifier(.init(namespace: namespace, ordinal: $0)))
            } : []
        return .init(id: .init(namespace: namespace, ordinal: ordinal), declaration: declaration,
                     methods: includeOperations ? methodsByOwner[declaration.path] ?? [] : [],
                     facets: facets, relationships: relationships,
                     valueOperations: valueOperations, collectionOperations: collectionOperations)
    }

    private func declarations(_ ordinals: [Int], page: SBJSchemaPageRequest, truncated: Bool) -> SBJSchemaResponse {
        guard let result = paginated(ordinals, request: page, truncated: truncated, transform: {
            record(at: $0, facets: Self.navigationFacets)
        }) else { return .failure(.invalidPagination(page)) }
        return .discovery(.declarations(result))
    }

    private func paginated<Input, Output: Sendable>(_ items: [Input], request: SBJSchemaPageRequest,
                                                   truncated: Bool, transform: (Input) -> Output) -> SBJSchemaPage<Output>? {
        guard request.offset >= 0, request.offset <= items.count, request.limit > 0 else { return nil }
        // Subtraction before addition avoids integer overflow for untrusted limits.
        let end = request.offset + min(request.limit, items.count - request.offset)
        let continuation: SBJSchemaPage<Output>.Continuation
        if end < items.count { continuation = .next(offset: end) }
        else { continuation = truncated ? .truncated : .complete }
        return .init(elements: items[request.offset..<end].map(transform), offset: request.offset,
                     total: truncated ? nil : items.count, continuation: continuation)
    }
}

private extension SBJPartialDeclarationPath {
    /// Ordered exact-component match, with full paths preferred over suffixes
    /// and suffixes over other subsequences. Ties retain catalog order.
    /// A score is a navigation hint, never resolution or semantic relevance.
    func score(for path: SBJDeclarationPath) -> Double? {
        let keys = path.flatMap { step -> [String] in
            switch step {
            case .property(let name): [name]
            case .member: ["*"]
            case .optionalMember: ["?"]
            case .dictionaryKey: ["key"]
            case .dictionaryValue: ["value"]
            case .enumPayload(let caseName, let name): [caseName, name]
            }
        }
        guard !keys.isEmpty, components.count <= keys.count else { return nil }
        var matched = 0
        for key in keys where matched < components.count {
            if key == components[matched] { matched += 1 }
        }
        guard matched == components.count else { return nil }
        if keys == components { return 3 }
        if keys.suffix(components.count).elementsEqual(components) { return 2 + Double(components.count) / Double(keys.count) }
        return Double(components.count) / Double(keys.count)
    }
}
