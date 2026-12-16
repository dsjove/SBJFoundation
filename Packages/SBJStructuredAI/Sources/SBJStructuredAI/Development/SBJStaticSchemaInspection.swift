#if DEBUG
import SBJStructuredSemantics
import Foundation
import SBJLocalization
import SBJStructure

/// Package-only access for the development playground. The canonical DSL
/// remains internal, and this inspector is not part of the consumer API.
package struct SBJStaticSchemaInspection {
    private let source: SBJSchemaActor
    private let projection: SBJStaticSchemaProjection
    private let ids: [SBJDeclarationID]

    package init(type: Any.Type) {
        let source = SBJSchemaActor(type: type, options: .all, maximumDepth: 64)
        self.source = source
        projection = SBJStaticSchemaProjection(source: source)
        ids = source.staticRecords.map(\.id)
    }

    package struct Row: Identifiable {
        package let id: Int
        package let path: String
        package let title: String?
        package let aliases: [String]
        package let typeName: String
        package let depth: Int
        package let hasUndisclosedChildren: Bool
        package let isTruncated: Bool
        package let includesDetails: Bool
    }

    package struct Detail {
        package let path: String
        package let title: String
        package let aliases: [String]
        package let summary: String?
        package let details: String?
        package let typeName: String
        package let constraints: [String]
        package let methods: [String]
        package let isWritable: Bool
        package let isAtomic: Bool
        package let isTruncated: Bool
    }

    package func rows(schema: SBJAIInitialSchema, nomenclature: SBJAINomenclatureDisclosure) throws -> [Row] {
        let projected = try projection.project(schema: schema, nomenclature: nomenclature)
        var depths: [SBJDeclarationID: Int] = [:]
        return projected.declarations.map { declaration in
            let depth = depths[declaration.id] ?? 0
            for child in declaration.children { depths[child] = depth + 1 }
            return .init(id: declaration.id.ordinal, path: display(declaration.path),
                         title: declaration.nomenclature?.nonEmptyTitle, aliases: declaration.nomenclature?.aliases ?? [],
                         typeName: declaration.typeName ?? "", depth: depth,
                         hasUndisclosedChildren: declaration.hasUndisclosedChildren,
                         isTruncated: declaration.isTruncated, includesDetails: declaration.details != nil)
        }
    }

    /// A metatype-only encoding experiment. The caller chooses a concrete
    /// disclosure policy; automatic model-resource selection is not performed here.
    package struct EncodedProjection {
        package let text: String
        package let utf8Bytes: Int
        package let characterCount: Int
    }

    package func encodeSchema(schema: SBJAIInitialSchema, nomenclature: SBJAINomenclatureDisclosure,
                              anchors: Bool) throws -> EncodedProjection {
        let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: anchors),
            context: .init(nomenclature: nomenclature, maximumUTF8Bytes: 1_000_000))
        let evidence = try encoder.encode(projection.project(schema: schema, nomenclature: nomenclature))
        return .init(text: evidence.text, utf8Bytes: evidence.utf8Bytes, characterCount: evidence.characterCount)
    }

    /// The developer explicitly requests complete declaration metadata by its
    /// issued ID. This is an actual discovery exchange, not a live data read.
    package func inspect(ordinal: Int) -> Detail? {
        guard ids.indices.contains(ordinal) else { return nil }
        let request = SBJSchemaRequest.discovery(.inspect(.init(address: .identifier(ids[ordinal]), facets: [.structure, .nomenclature, .constraints, .operations, .relationships])))
        guard case .discovery(.inspection(let record)) = source.respond(to: request) else { return nil }
        guard let declaration = try? projection.project(record: record, nomenclature: .complete) else { return nil }
        let constraints: [String] = (declaration.details?.constraints ?? []).map { String(describing: $0) }
        let methods: [String] = declaration.methods.map { method in
            guard let details = method.details else { return method.identifier.sourceName }
            let parameters = details.parameters.map { "\($0.name): \(String(describing: $0.valueType))" }.joined(separator: ", ")
            return "\(method.identifier.sourceName)(\(parameters)) → \(String(describing: details.returnType)) [\(method.effect)]"
        }
        let nomenclature = declaration.nomenclature
        guard let typeName = declaration.typeName, let writable = declaration.isWritable,
              let atomic = declaration.isAtomic else { return nil }
        return Detail(path: display(declaration.path), title: record.declaration.primaryName,
                      aliases: nomenclature?.aliases ?? [], summary: nomenclature?.summary,
                      details: nomenclature?.details, typeName: typeName,
                      constraints: constraints, methods: methods, isWritable: writable,
                      isAtomic: atomic, isTruncated: declaration.isTruncated)
    }

    package enum RuntimeOperation: String, CaseIterable, Identifiable {
        case value, count, presence, members
        package var id: Self { self }
    }

    package struct RuntimeResult {
        package let status: String
        package let rows: [String]
        package let nextOffset: Int?
    }

    /// Explicit developer action. The static inspector and its projection
    /// still do not retain or receive a live instance during static inspection.
    @MainActor
    package func runtime<Root>(ordinal: Int, instance: Root, operation: RuntimeOperation,
                               allMembers: Bool, offset: Int, limit: Int) async -> RuntimeResult {
        guard ids.indices.contains(ordinal),
              let path = source.declarationPath(for: .identifier(ids[ordinal])) else {
            return .init(status: "Unknown declaration", rows: [], nextOffset: nil)
        }
        let host = SBJAIHost<Root>(read: {
            .init(id: "playground", revision: 0, content: instance,
                  isolation: .valueSemantic, allowsEditing: false)
        })
        let actor = SBJRuntimeSchemaActor(source: source, host: host)
        // The developer explicitly selects wildcard traversal; no missing
        // member binding is silently supplied by the inspector or actor.
        let members: [SBJMemberSelection] = allMembers ? path.indices.compactMap {
            path[$0] == .member ? .init(stepIndex: $0, selector: .all) : nil
        } : []
        let selection = SBJStructuralSelection.declaration(.identifier(ids[ordinal]), members: members)
        let page = SBJSchemaPageRequest(offset: offset, limit: limit)
        let response: SBJSchemaResponse
        switch operation {
        case .members:
            let resolved = await actor.respond(to: .selection(.resolve(selection, page: .init(offset: 0, limit: 2))))
            guard case .selection(.resolved(let result)) = resolved,
                  result.total == 1, let parent = result.elements.first else {
                if case .failure(let failure) = resolved { return runtimeFailure(failure) }
                return .init(status: "Choose one concrete collection declaration to enumerate.", rows: [], nextOffset: nil)
            }
            response = await actor.respond(to: .selection(.enumerate(parent.address, page: page)))
        case .value, .count, .presence:
            let projection: SBJReadProjection
            switch operation {
            case .value: projection = .value
            case .count: projection = .count
            case .presence: projection = .presence
            case .members: return .init(status: "Unsupported request", rows: [], nextOffset: nil)
            }
            response = await actor.respond(to: .read(.init(selection: selection, projection: projection, page: page)))
        }
        switch response {
        case .read(let result):
            let next: Int?
            if case .next(let offset) = result.continuation { next = offset } else { next = nil }
            return .init(status: "\(result.elements.count) evidence records (total \(result.total.map(String.init) ?? "unknown"))",
                         rows: result.elements.map { evidence in
                             let path = display(evidence.address.declaration)
                             let identity = evidence.address.identityPath.joined(separator: " / ")
                             return "\(path)\n\(identity)\n\(String(describing: evidence.content))" + (evidence.state.map { "\nState: \($0)" } ?? "")
                         }, nextOffset: next)
        case .selection(.members(let result)):
            let next: Int?
            if case .next(let offset) = result.members.continuation { next = offset } else { next = nil }
            return .init(status: "\(result.members.elements.count) members (\(result.unaddressableCount) unaddressable)",
                         rows: result.members.elements.map { member in
                             "\(member.title ?? member.identity)\n\(member.identity)" + (member.ordinal.map { " · index \($0)" } ?? "") + (member.dictionaryKey.map { "\nKey: \($0)" } ?? "")
                         }, nextOffset: next)
        case .failure(let failure): return runtimeFailure(failure)
        default: return .init(status: "Unexpected response", rows: [], nextOffset: nil)
        }
    }

    private func runtimeFailure(_ failure: SBJSchemaFailure) -> RuntimeResult {
        // Development-only diagnostics, not a wire encoding or semantic parser.
        if case .memberRequired(let requirement) = failure {
            return .init(status: "Explicit member selection required at step \(requirement.stepIndex).",
                         rows: requirement.available.members.elements.map { "\($0.title ?? $0.identity) · \($0.identity)" }, nextOffset: nil)
        }
        return .init(status: String(describing: failure), rows: [], nextOffset: nil)
    }

    // A human-readable development display, never a parsed or executable path.
    private func display(_ path: SBJDeclarationPath) -> String {
        "$" + path.map { step in
            switch step {
            case .property(let name): "[\(String(reflecting: name))]"
            case .member: "[*]"
            case .optionalMember: "[?]"
            case .dictionaryKey: "[key]"
            case .dictionaryValue: "[value]"
            case .enumPayload(let caseName, let name): "[case: \(String(reflecting: caseName)), payload: \(String(reflecting: name))]"
            }
        }.joined()
    }
}
#endif
