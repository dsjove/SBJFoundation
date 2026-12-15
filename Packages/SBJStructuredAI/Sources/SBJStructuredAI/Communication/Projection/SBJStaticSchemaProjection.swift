import SBJStructuredSemantics
import SBJLocalization
import SBJStructure

/// Selected static knowledge, not an encoding. Omitted supplementary metadata
/// is not present in the projected records. No live value enters projection.
struct SBJProjectedSchema: Sendable {
    let schema: SBJAIInitialSchema
    let nomenclature: SBJAINomenclatureDisclosure
    let declarations: [SBJProjectedDeclaration]
    /// The underlying finite catalog stopped expanding at a cycle or depth bound.
    let isCatalogTruncated: Bool
}

struct SBJProjectedDeclaration: Sendable {
    let id: SBJDeclarationID
    let path: SBJDeclarationPath
    /// Identity and truncation are always present. Other metadata is selected
    /// by facet, independently of the nomenclature policy.
    let facets: Set<SBJDeclarationFacet>
    let kind: SBJStructuralSemanticKind?
    let typeName: String?
    let optionalDepth: Int?
    let isAtomic: Bool?
    let isWritable: Bool?
    let nomenclature: SBJNomenclature?
    let cases: [EnumerationCase]
    let methods: [Method]
    let children: [SBJDeclarationID]
    let hasUndisclosedChildren: Bool
    let isTruncated: Bool
    /// Nil in an abbreviated projection. Inspect the declaration for details.
    let details: Details?

    struct EnumerationCase: Sendable {
        let sourceName: String
        let nomenclature: SBJNomenclature?
    }

    struct Details: Sendable {
        let structure: Structure?
        struct Structure: Sendable {
            let declaredType: Any.Type
            let unwrappedType: Any.Type
            let propertyKind: SBJPropertyKind?
            let storage: SBJPropertyStorage?
            let visibility: SBJPropertyVisibility?
            let access: SBJPropertyAccess
        }
        let constraints: [SBJPropertyConstraint]?
        let hints: [SBJPropertyHint]?
        let valueOperations: Set<SBJValueOperationKind>?
        let collectionOperations: Set<SBJCollectionOperationKind>?
    }

    struct Method: Sendable {
        let identifier: SBJMethodIdentifier
        let nomenclature: SBJNomenclature?
        let effect: SBJStructuralMethodEffect
        let isReceiverWritable: Bool
        let details: Details?

        struct Details: Sendable {
            let returnType: Any.Type
            let isMutating: Bool
            let isThrowing: Bool
            let visibility: SBJPropertyVisibility
            let parameters: [Parameter]
        }

        struct Parameter: Sendable {
            let name: String
            let label: String?
            let valueType: Any.Type
            let defaultExpression: String?
            let nomenclature: SBJNomenclature?
        }
    }
}

enum SBJStaticProjectionError: Error, Equatable {
    case invalidOutlineDepth(Int)
    case automaticRequiresResourcePolicy
    case incompleteCatalog
    case foreignDeclaration
}

/// Builds concrete disclosure candidates. Automatic resource selection belongs
/// to the future communication layer; it may request and measure candidates
/// from this same implementation without changing the actor or the encoder.
struct SBJStaticSchemaProjection {
    private let catalog: SBJStructuralSemanticCatalog
    private let records: [SBJDeclarationRecord]
    private let byID: [SBJDeclarationID: SBJDeclarationRecord]

    init(source: SBJSchemaActor) {
        catalog = source.catalog
        let records = source.staticRecords
        self.records = records
        byID = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
    }

    func dataDefinition(options: SBJDataDefinitionOptions) -> SBJProjectedDataDefinition {
        catalog.dataDefinition(options: options)
    }

    func project(schema: SBJAIInitialSchema, nomenclature: SBJAINomenclatureDisclosure) throws -> SBJProjectedSchema {
        guard schema != .automatic, nomenclature != .automatic else {
            throw SBJStaticProjectionError.automaticRequiresResourcePolicy
        }
        let truncated = records.contains { $0.declaration.truncated }
        let selected: [SBJDeclarationRecord]
        let includeDetails: Bool
        switch schema {
        case .dataDefinition, .discovery:
            selected = []
            includeDetails = false
        case .outline(let depth):
            guard depth > 0 else { throw SBJStaticProjectionError.invalidOutlineDepth(depth) }
            let depths = declarationDepths
            selected = records.filter { (depths[$0.id] ?? Int.max) <= depth }
            includeDetails = false
        case .catalog:
            selected = records
            includeDetails = false
        case .complete:
            guard !truncated else { throw SBJStaticProjectionError.incompleteCatalog }
            selected = records
            includeDetails = true
        case .automatic:
            throw SBJStaticProjectionError.automaticRequiresResourcePolicy
        }
        let selectedIDs = Set(selected.map(\.id))
        let declarations = selected.map { record in
            record.projected(nomenclature: nomenclature, includeDetails: includeDetails, selectedIDs: selectedIDs,
                             knownChildren: record.containedIDs.count)
        }
        return .init(schema: schema, nomenclature: nomenclature, declarations: declarations, isCatalogTruncated: truncated)
    }

    /// Project on-demand records using exactly the same metadata selection as initial disclosure.
    /// The raw catalog record is internal authority, never a wire representation.
    func project(record: SBJDeclarationRecord, nomenclature: SBJAINomenclatureDisclosure) throws -> SBJProjectedDeclaration {
        guard nomenclature != .automatic else { throw SBJStaticProjectionError.automaticRequiresResourcePolicy }
        guard let authoritative = byID[record.id], authoritative.declaration.path == record.declaration.path else {
            throw SBJStaticProjectionError.foreignDeclaration
        }
        return record.projected(nomenclature: nomenclature, includeDetails: true,
                                selectedIDs: Set(record.containedIDs), knownChildren: authoritative.containedIDs.count)
    }

    /// Navigation is abbreviated like an initial catalog; inspect supplies
    /// the detailed facets and explicit relationships on demand.
    func projectNavigation(record: SBJDeclarationRecord, nomenclature: SBJAINomenclatureDisclosure) throws -> SBJProjectedDeclaration {
        guard nomenclature != .automatic else { throw SBJStaticProjectionError.automaticRequiresResourcePolicy }
        guard let authoritative = byID[record.id], authoritative.declaration.path == record.declaration.path else {
            throw SBJStaticProjectionError.foreignDeclaration
        }
        return record.projected(nomenclature: nomenclature, includeDetails: false,
                                selectedIDs: [], knownChildren: authoritative.containedIDs.count)
    }

    /// Depth counts actual declaration relationships, not virtual dictionary
    /// member slots. Root = 0, immediate discoverable children = 1.
    private var declarationDepths: [SBJDeclarationID: Int] {
        var depths: [SBJDeclarationID: Int] = [:]
        for record in records {
            if record.declaration.path.isEmpty { depths[record.id] = 0 }
            guard let depth = depths[record.id] else { continue }
            for child in record.containedIDs { depths[child] = depth + 1 }
        }
        return depths
    }
}

private extension SBJDeclarationRecord {
    var containedIDs: [SBJDeclarationID] {
        relationships.compactMap { relationship in
            guard case .containment = relationship.kind,
                  case .identifier(let id) = relationship.target else { return nil }
            return id
        }
    }

    func projected(nomenclature policy: SBJAINomenclatureDisclosure, includeDetails: Bool,
                   selectedIDs: Set<SBJDeclarationID>, knownChildren: Int) -> SBJProjectedDeclaration {
        let includesStructure = facets.contains(.structure)
        let includesConstraints = facets.contains(.constraints)
        let includesOperations = facets.contains(.operations)
        let effectivePolicy: SBJAINomenclatureDisclosure = facets.contains(.nomenclature) ? policy : .onDemand
        let children = containedIDs
        let visibleChildren = children.filter { selectedIDs.contains($0) }
        let details: SBJProjectedDeclaration.Details? = includeDetails && (includesStructure || includesConstraints || includesOperations) ? .init(
            structure: includesStructure ? .init(declaredType: declaration.declaredType, unwrappedType: declaration.unwrappedType,
                propertyKind: declaration.propertyKind, storage: declaration.storage,
                visibility: declaration.visibility, access: declaration.access) : nil,
            constraints: includesConstraints ? declaration.constraints : nil, hints: includesConstraints ? declaration.hints : nil,
            valueOperations: includesOperations ? valueOperations : nil, collectionOperations: includesOperations ? collectionOperations : nil) : nil
        return .init(id: id, path: declaration.path, facets: facets,
                     kind: includesStructure ? declaration.kind : nil,
                     typeName: includesStructure ? declaration.typeName : nil,
                     optionalDepth: includesStructure ? declaration.optionalDepth : nil,
                     isAtomic: includesStructure ? declaration.isAtomic : nil,
                     isWritable: includesStructure ? declaration.isWritable : nil,
                     nomenclature: (declaration.nomenclature ?? .init(title: declaration.primaryName)).projected(policy: effectivePolicy, primaryName: declaration.primaryName),
                     cases: (includesStructure || effectivePolicy != .onDemand ? declaration.cases : []).map { item in
                         .init(sourceName: item.sourceName,
                               nomenclature: (item.nomenclature ?? .init(title: item.primaryName)).projected(policy: effectivePolicy, primaryName: item.primaryName))
                     },
                     methods: includesOperations ? methods.map { $0.projected(nomenclature: effectivePolicy, includeDetails: includeDetails) } : [],
                     children: visibleChildren, hasUndisclosedChildren: visibleChildren.count != knownChildren || declaration.truncated,
                     isTruncated: declaration.truncated, details: details)
    }
}

private extension SBJStructuralSemanticMethod {
    func projected(nomenclature policy: SBJAINomenclatureDisclosure, includeDetails: Bool) -> SBJProjectedDeclaration.Method {
        let details: SBJProjectedDeclaration.Method.Details? = includeDetails ? .init(
            returnType: definition.returnType, isMutating: definition.isMutating,
            isThrowing: definition.isThrowing, visibility: definition.visibility,
            parameters: definition.parameters.map { parameter in
                .init(name: parameter.name, label: parameter.label, valueType: parameter.valueType,
                      defaultExpression: parameter.defaultExpression,
                      nomenclature: (parameter.nomenclature ?? .init(title: parameter.displayName)).projected(policy: policy, primaryName: parameter.primaryName))
            }) : nil
        return .init(identifier: definition.identifier,
                     nomenclature: definition.nomenclature.projected(policy: policy, primaryName: definition.primaryName),
                     effect: definition.effect, isReceiverWritable: isReceiverWritable, details: details)
    }
}

private extension SBJNomenclature {
    /// Essential titles and aliases apply recursively to declared subordinate
    /// meanings as well. No summaries, details, symbols or accessibility data
    /// survive that policy. Complete preserves the declared descriptor.
    func projected(policy: SBJAINomenclatureDisclosure, primaryName: String) -> SBJNomenclature? {
        switch policy {
        case .onDemand, .automatic:
            return nil
        case .essential:
            return .init(title: primaryName, aliases: aliases,
                         children: Dictionary(uniqueKeysWithValues: children.compactMap { key, value in
                             value.projected(policy: policy, primaryName: SBJNomenclature.resolvedTitle(value, fallback: key.uncamelCased)).map { (key, $0) }
                         }))
        case .complete:
            guard title != primaryName else { return self }
            return .init(title: primaryName, summary: summary, details: details, aliases: aliases,
                         symbol: symbol, accessibilityLabel: accessibilityLabel,
                         accessibilityHint: accessibilityHint, children: children)
        }
    }
}
