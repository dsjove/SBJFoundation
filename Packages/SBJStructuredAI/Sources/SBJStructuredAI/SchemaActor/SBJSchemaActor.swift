import SBJStructuredSemantics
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
    private let namedPaths: [NamedPath]
    private let knownComponents: Set<String>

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
        let paths = catalog.declarations.map { NamedPath(declaration: $0, catalog: catalog, ordinals: ordinals) }
        namedPaths = paths
        knownComponents = Set(paths.flatMap { $0.variants.flatMap { $0.flatMap { $0.names } } })
    }

    func respond(to request: SBJSchemaRequest) -> SBJSchemaResponse {
        switch request {
        case .discovery(let discovery): discover(discovery)
        case .selection, .read, .execute: .failure(.unsupportedOperation)
        }
    }

    /// Static path requests never construct or read a document.
    func respond(toPath request: SBJPathRequest) -> SBJPathResponse {
        let navigation = SBJPathNavigation(catalog: catalog, source: .declarations, limit: 10_000)
        do throws(SBJPathFailure.Reason) {
            switch request {
            case .resolve(let keys): return .resolve(try SBJPathResolution(navigation: navigation, limits: .standard).resolve(keys))
            case .describe(let path): return .describe(try navigation.describe(path))
            case .read, .write, .transform: return .failure(.init(path: request.exactPath, reason: .unsupportedOperation))
            }
        } catch { return .failure(.init(path: request.exactPath, reason: error)) }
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
            // Exact comparison of explicit declared titles or canonical keys.
            // Aliases are linguistic hints for the LLM, not matching inputs.
            let unrecognized = partial.components.filter { !knownComponents.contains($0) }
            let recognized = partial.components.filter { knownComponents.contains($0) }
            let ranked = catalog.ranked(limit: catalog.declarations.count) { declaration in
                guard let ordinal = ordinals[declaration.path] else { return .nan }
                return namedPaths[ordinal].score(for: recognized) ?? .nan
            }.compactMap { item -> (ordinal: Int, score: Double)? in
                guard let ordinal = ordinals[item.declaration.path] else { return nil }
                return (ordinal, item.score)
            }
            guard let result = paginated(ranked, request: page, truncated: catalog.declarations.contains(where: \.truncated), transform: { item in
                SBJDeclarationMatch(declaration: record(at: item.ordinal, facets: Self.navigationFacets),
                                    primaryPath: namedPaths[item.ordinal].primaryPath, score: item.score)
            }) else { return .failure(.invalidPagination(page)) }
            return .discovery(.matches(result, unrecognizedComponents: unrecognized))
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

/// A static path has exact declared primary names and canonical keys. Neither
/// an alias nor a runtime collection member is a declared path component.
private struct NamedPath: Sendable {
    struct Component: Sendable {
        let primary: String
        let names: [String]

        init(primary: String, key: String) {
            self.primary = primary
            names = primary == key ? [key] : [primary, key]
        }
    }

    let primaryPath: [String]
    let variants: [[Component]]

    init(declaration: SBJStructuralSemanticDeclaration, catalog: SBJStructuralSemanticCatalog,
         ordinals: [SBJDeclarationPath: Int]) {
        func at(_ path: SBJDeclarationPath) -> SBJStructuralSemanticDeclaration? {
            ordinals[path].map { catalog.declarations[$0] }
        }
        func component(_ path: SBJDeclarationPath, key: String) -> Component {
            .init(primary: at(path)?.primaryName ?? key, key: key)
        }
        var components: [Component] = []
        var prefix: SBJDeclarationPath = []
        for step in declaration.path {
            let parent = prefix
            prefix.append(step)
            switch step {
            case .property(let key): components.append(component(prefix, key: key))
            case .member: components.append(component(prefix, key: "*"))
            case .optionalMember: components.append(.init(primary: "?", key: "?"))
            case .dictionaryKey: components.append(component(prefix, key: "key"))
            case .dictionaryValue: components.append(component(prefix, key: "value"))
            case .enumPayload(let caseName, let key):
                let meaning = at(parent)?.cases.first { $0.sourceName == caseName }
                components.append(.init(primary: meaning?.primaryName ?? caseName, key: caseName))
                components.append(component(prefix, key: key))
            }
        }
        let root = at([]).map { Component(primary: $0.primaryName, key: $0.typeName) }
        primaryPath = components.map(\.primary)
        var paths = [components]
        // A case is a static meaning, not a separately addressable value.
        // Matching it can discover the owning enumeration and its case metadata.
        paths += declaration.cases.map { components + [.init(primary: $0.primaryName, key: $0.sourceName)] }
        if let root { paths += paths.map { [root] + $0 } }
        variants = paths
    }

    /// Full matches, then suffixes, then ordered subsequences. Ranking is a
    /// navigation hint; it does not choose an address or authorize execution.
    func score(for requested: [String]) -> Double? {
        guard !requested.isEmpty else { return nil }
        return variants.compactMap { path -> Double? in
            guard requested.count <= path.count else { return nil }
            var matched = 0
            for part in path where matched < requested.count {
                if part.names.contains(requested[matched]) { matched += 1 }
            }
            guard matched == requested.count else { return nil }
            if path.count == requested.count { return 3 }
            let ratio = Double(requested.count) / Double(path.count)
            if zip(path.suffix(requested.count), requested).allSatisfy({ $0.0.names.contains($0.1) }) { return 2 + ratio }
            return ratio
        }.max()
    }
}
