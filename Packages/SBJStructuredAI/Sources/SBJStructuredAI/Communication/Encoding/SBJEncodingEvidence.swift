import Foundation
import SBJStructure
import SBJLocalization

private typealias N = SBJEncodingNode
private func s<T>(_ value: T) -> N { .string(String(describing: value)) }
private func strings(_ values: [String]) -> N { .list(values, N.string) }
private func encodePath(_ steps: SBJDeclarationPath) -> N {
    .list(steps) { step in
        switch step {
        case .property(let name): .tag("property", ["name": .string(name)])
        case .member: .string("member")
        case .optionalMember: .string("optionalMember")
        case .dictionaryKey: .string("dictionaryKey")
        case .dictionaryValue: .string("dictionaryValue")
        case .enumPayload(let name, let field): .tag("enumPayload", ["case": .string(name), "name": .string(field)])
        }
    }
}
private func encodeID(_ value: SBJDeclarationID, namespace: String?) -> N {
    if value.namespace == namespace { return .integer(value.ordinal) }
    return .object(["namespace": .string(value.namespace), "ordinal": .integer(value.ordinal)])
}
private func address(_ value: SBJDeclarationAddress) -> N {
    switch value { case .path(let p): .tag("path", ["steps": encodePath(p)]); case .identifier(let i): .tag("identifier", ["id": encodeID(i, namespace: nil)]) }
}
private func revision(_ value: SBJDocumentRevision) -> N { .object(["documentID": .string(value.documentID), "revision": .integer(value.revision)]) }
private func instance(_ value: SBJInstanceAddress) -> N { .object(["declaration": encodePath(value.declaration), "identityPath": strings(value.identityPath), "observedAt": revision(value.observedAt), "isPositional": .boolean(value.isPositional)]) }
private func reference(_ value: SBJResolvedReference) -> N { .object(["address": instance(value.address), "referenceID": .string(value.referenceID)]) }
private func method(_ value: SBJMethodIdentifier) -> N { .object(["sourceName": .string(value.sourceName), "parameters": .list(value.parameters) { .object(["label": .optional($0.label, N.string), "type": .string($0.typeName)]) }, "returnType": .string(value.returnTypeName)]) }
private func page<T>(_ value: SBJSchemaPage<T>, _ encode: (T) throws -> N) rethrows -> N {
    let continuation: N
    switch value.continuation { case .complete: continuation = .string("complete"); case .truncated: continuation = .string("truncated"); case .next(let offset): continuation = .tag("next", ["offset": .integer(offset)]) }
    return .object(["elements": .array(try value.elements.map(encode)), "offset": .integer(value.offset), "total": .optional(value.total) { .integer($0) }, "continuation": continuation])
}
private func encodeSymbol(_ symbol: SBJSymbol) -> N {
    // A bundle reference is declaration metadata, not a local filesystem path.
    switch symbol {
    case .system(let name): .tag("system", ["name": .string(name)])
    case .asset(let name, let bundle): .tag("asset", ["name": .string(name), "bundleIdentifier": .optional(bundle?.bundleIdentifier, N.string)])
    case .bundleImage(let name, let ext, let directory, let bundle): .tag("bundleImage", ["name": .string(name), "extension": .optional(ext, N.string), "subdirectory": .optional(directory, N.string), "bundleIdentifier": .optional(bundle?.bundleIdentifier, N.string)])
    }
}
private func encodeNomenclature(_ value: SBJNomenclature) -> N {
    var fields: [String: N] = ["title": .string(value.title), "aliases": strings(value.aliases)]
    if let summary = value.summary { fields["summary"] = .string(summary) }
    if let details = value.details { fields["details"] = .string(details) }
    if let symbol = value.symbol { fields["symbol"] = encodeSymbol(symbol) }
    if let label = value.accessibilityLabel { fields["accessibilityLabel"] = .string(label) }
    if let hint = value.accessibilityHint { fields["accessibilityHint"] = .string(hint) }
    if !value.children.isEmpty { fields["children"] = .object(value.children.mapValues(encodeNomenclature)) }
    return .object(fields)
}
extension SBJSchemaValue {
    var encodingNode: SBJEncodingNode {
        switch self {
        case .null: .tag("null", [:])
        case .bool(let v): .tag("bool", ["value": .boolean(v)])
        case .signed(let v): .tag("signed", ["value": .integer(v)])
        case .unsigned(let v): .tag("unsigned", ["value": .integer(v)])
        case .number(let v): .tag("number", ["value": v.isFinite ? .number(String(v)) : s(v)])
        case .decimal(let v): .tag("decimal", ["value": .string(NSDecimalNumber(decimal: v).stringValue)])
        case .text(let v): .tag("text", ["value": .string(v)])
        case .date(let v): .tag("date", ["secondsSince1970": v.timeIntervalSince1970.isFinite ? .number(String(v.timeIntervalSince1970)) : s(v.timeIntervalSince1970)])
        case .url(let v): .tag("url", ["value": .string(v.absoluteString)])
        case .data(let v): .tag("data", ["base64": .string(v.base64EncodedString())])
        case .array(let v): .tag("array", ["value": .array(v.map(\.encodingNode))])
        case .object(let v): .tag("object", ["value": .object(v.mapValues(\.encodingNode))])
        case .dictionary(let v): .tag("dictionary", ["entries": .list(v) { .object(["key": $0.key.encodingNode, "value": $0.value.encodingNode]) }])
        case .enumeration(let name, let payload): .tag("enumeration", ["case": .string(name), "payload": .object(payload.mapValues(\.encodingNode))])
        case .measurement(let amount, let unit): .tag("measurement", ["amount": .string(NSDecimalNumber(decimal: amount).stringValue), "unit": .string(unit)])
        }
    }
}
extension SBJProjectedSchema {
    var encodingNode: SBJEncodingNode {
        let namespace = declarations.first?.id.namespace
        var fields: [String: N] = ["schema": s(schema), "nomenclature": s(nomenclature), "catalogTruncated": .boolean(isCatalogTruncated),
                                    "declarations": .list(declarations) { $0.encodingNode(namespace: namespace) }]
        if let namespace { fields["namespace"] = .string(namespace) }
        return .tag("schema", fields)
    }
}
private extension SBJProjectedDeclaration {
    func encodingNode(namespace: String?) -> N {
        var f: [String: N] = ["id": encodeID(self.id, namespace: namespace), "path": encodePath(self.path), "facets": strings(facets.map { String(describing: $0) }.sorted()), "children": .list(children) { encodeID($0, namespace: namespace) }, "undisclosedChildren": .boolean(hasUndisclosedChildren), "truncated": .boolean(isTruncated)]
        if let kind { f["kind"] = s(kind) }; if let typeName { f["type"] = .string(typeName) }
        if let optionalDepth { f["optionalDepth"] = .integer(optionalDepth) }; if let isAtomic { f["atomic"] = .boolean(isAtomic) }; if let isWritable { f["writable"] = .boolean(isWritable) }
        if let meaning = self.nomenclature { f["nomenclature"] = encodeNomenclature(meaning) }
        if !cases.isEmpty { f["cases"] = .list(cases) { item in var c: [String: N] = ["name": .string(item.sourceName)]; if let m = item.nomenclature { c["nomenclature"] = encodeNomenclature(m) }; return .object(c) } }
        if !methods.isEmpty { f["methods"] = .list(methods) { item in
            var m: [String: N] = ["identifier": method(item.identifier), "effect": s(item.effect), "receiverWritable": .boolean(item.isReceiverWritable)]
            if let meaning = item.nomenclature { m["nomenclature"] = encodeNomenclature(meaning) }
            if let d = item.details {
                m["returnType"] = s(d.returnType); m["mutating"] = .boolean(d.isMutating); m["throwing"] = .boolean(d.isThrowing); m["visibility"] = s(d.visibility)
                m["parameters"] = .list(d.parameters) { p in var fields: [String: N] = ["name": .string(p.name), "label": .optional(p.label, N.string), "type": s(p.valueType), "defaultExpression": .optional(p.defaultExpression, N.string)]; if let meaning = p.nomenclature { fields["nomenclature"] = encodeNomenclature(meaning) }; return .object(fields) }
            }
            return .object(m)
        } }
        if let d = details {
            if let st = d.structure { f["structure"] = .object(["declaredType": s(st.declaredType), "unwrappedType": s(st.unwrappedType), "propertyKind": .optional(st.propertyKind, s), "storage": .optional(st.storage, s), "visibility": .optional(st.visibility, s), "access": s(st.access)]) }
            if let c = d.constraints { f["constraints"] = .list(c, s) }; if let h = d.hints { f["hints"] = .list(h, s) }
            if let v = d.valueOperations { f["valueOperations"] = strings(v.map { String(describing: $0) }.sorted()) }
            if let v = d.collectionOperations { f["collectionOperations"] = strings(v.map { String(describing: $0) }.sorted()) }
        }
        return .object(f)
    }
}

private func member(_ v: SBJRuntimeMember) -> N {
    .object(["address": instance(v.address), "identity": .string(v.identity), "title": .optional(v.title, N.string), "ordinal": .optional(v.ordinal) { .integer($0) }, "dictionaryKey": .optional(v.dictionaryKey) { $0.encodingNode }])
}
private func members(_ v: SBJMemberPage) -> N { .object(["collection": instance(v.collection), "members": page(v.members, member), "unaddressableCount": .integer(v.unaddressableCount)]) }
private func requirement(_ v: SBJMemberRequirement) -> N { .object(["action": s(v.action), "declaration": address(v.declaration), "stepIndex": .integer(v.stepIndex), "available": members(v.available)]) }
private func child(_ v: SBJReadChild) -> N {
    switch v { case .field(let a, let title): .tag("field", ["address": address(a), "title": .string(title)]); case .member(let m): .tag("member", ["member": member(m)]) }
}
private func encodeRead(_ v: SBJReadEvidence) -> N {
    let content: N
    switch v.content {
    case .value(let x): content = .tag("value", ["value": x.encodingNode])
    case .description(let x): content = .tag("description", ["value": x.encodingNode])
    case .count(let x): content = .tag("count", ["value": .integer(x)])
    case .presence(let x): content = .tag("presence", ["value": .boolean(x)])
    case .children(let x): content = .tag("children", ["page": page(x, child)])
    case .state(let x): content = .tag("state", ["state": s(x)])
    case .unavailable: content = .tag("unavailable", [:])
    }
    return .object(["address": instance(v.address), "title": .string(v.title), "content": content, "state": .optional(v.state, s), "collectionCount": .optional(v.collectionCount) { .integer($0) }, "writable": .boolean(v.isWritable)])
}
private func calculation(_ v: SBJCalculationEvidence) -> N {
    .object(["receiver": instance(v.receiver), "method": method(v.method), "value": .optional(v.value) { $0.encodingNode }])
}
private func change(_ v: SBJSchemaChange) -> N { .object(["address": instance(v.address), "before": .optional(v.before) { $0.encodingNode }, "after": .optional(v.after) { $0.encodingNode }]) }
private func encodeFailure(_ v: SBJSchemaFailure) -> N {
    switch v {
    case .unknownDeclaration(let a): .tag("unknownDeclaration", ["address": address(a)])
    case .unresolvedAddress(let a): .tag("unresolvedAddress", ["address": instance(a)])
    case .ambiguousSelection(let p): .tag("ambiguousSelection", ["candidates": page(p, reference)])
    case .staleReference(let r): .tag("staleReference", ["reference": reference(r)])
    case .staleRevision(let e, let a): .tag("staleRevision", ["expected": revision(e), "actual": .optional(a, revision)])
    case .memberRequired(let r): .tag("memberRequired", ["requirement": requirement(r)])
    case .invalidArgument(let i, let t, let d): .tag("invalidArgument", ["index": .integer(i), "expectedType": .string(t), "diagnostic": .string(d)])
    case .invalidSelection(let d): .tag("invalidSelection", ["diagnostic": .string(d)])
    case .invalidPagination(let p): .tag("invalidPagination", ["offset": .integer(p.offset), "limit": .integer(p.limit)])
    case .unsupportedOperation: .tag("unsupportedOperation", [:])
    case .validationFailed(let issues): .tag("validationFailed", ["issues": .list(issues) { .object(["address": .optional($0.address, instance), "code": .string($0.code), "description": .string($0.description)]) }])
    case .unauthorized: .tag("unauthorized", [:])
    case .unavailable: .tag("unavailable", [:])
    case .runtimeState(let a, let st): .tag("runtimeState", ["declaration": address(a), "state": s(st)])
    case .resourceLimit: .tag("resourceLimit", [:])
    }
}
extension SBJSchemaResponse {
    func encodingNode(projection: SBJStaticSchemaProjection, nomenclature: SBJAINomenclatureDisclosure) throws -> SBJEncodingNode {
        func project(_ record: SBJDeclarationRecord) throws -> N {
            try projection.project(record: record, nomenclature: nomenclature).encodingNode(namespace: nil)
        }
        switch self {
        case .discovery(let result):
            switch result {
            case .declarations(let p):
                let namespace = p.elements.first?.id.namespace
                return .tag("declarations", ["namespace": .optional(namespace, N.string), "page": try page(p) {
                    try projection.projectNavigation(record: $0, nomenclature: nomenclature).encodingNode(namespace: namespace)
                }])
            case .inspection(let r): return .tag("inspection", ["declaration": try project(r)])
            case .matches(let p, let unrecognized):
                let namespace = p.elements.first?.declaration.id.namespace
                return .tag("matches", ["namespace": .optional(namespace, N.string), "unrecognizedComponents": strings(unrecognized), "page": try page(p) {
                    .object(["declaration": try projection.projectNavigation(record: $0.declaration, nomenclature: nomenclature).encodingNode(namespace: namespace), "primaryPath": strings($0.primaryPath), "score": .number(String($0.score))])
                }])
            }
        case .selection(let result):
            switch result {
            case .members(let p): return .tag("members", ["page": members(p)])
            case .resolved(let p): return .tag("resolved", ["page": page(p, reference)])
            case .memberRequired(let r): return .tag("memberRequired", ["requirement": requirement(r)])
            case .revalidated(let r): return .tag("revalidated", ["reference": reference(r)])
            case .history(let p, let expired): return .tag("referenceHistory", ["page": page(p, reference), "expiredCount": .integer(expired)])
            }
        case .read(let p): return .tag("read", ["page": page(p, encodeRead)])
        case .execution(let result):
            switch result {
            case .calculation(let c): return .tag("calculation", ["evidence": calculation(c)])
            case .preview(let c, let changes): return .tag("preview", ["evidence": calculation(c), "changes": .list(changes, change)])
            case .proposal(let p):
                var fields: [String: N] = ["id": .string(p.id.uuidString), "basedOn": revision(p.basedOn), "status": .string("awaitingReview")]
                switch p.content {
                case .document(let changes): fields["changes"] = .list(changes, change)
                case .command(let c):
                    fields["receiver"] = instance(c.receiver)
                    fields["method"] = method(c.method)
                    fields["arguments"] = .list(c.arguments) { $0.encodingNode }
                    fields["destination"] = .object(["id": .string(c.destination.id), "title": .string(c.destination.title)])
                }
                return .tag("proposal", fields)
            case .receipt(let r): return r.encodingNode(includeDetails: true)
            }
        case .failure(let f): return .tag("failure", ["failure": encodeFailure(f)])
        }
    }
}

// Receipt projections keep the status and proposal identity even when details
// must be omitted; the complete receipt remains in the technical audit.
extension SBJSchemaExecutionReceipt {
    func encodingNode(includeDetails: Bool) -> SBJEncodingNode {
        var fields: [String: SBJEncodingNode] = ["proposalID": .string(proposalID.uuidString), "changeCount": .integer(changes.count)]
        if includeDetails { fields["changes"] = .list(changes, change) }
        else { fields["detailsOmitted"] = .boolean(true) }
        switch disposition {
        case .committed(let rev): fields["status"] = .string("committed"); fields["revision"] = revision(rev)
        case .rejected: fields["status"] = .string("rejected")
        case .invalidated: fields["status"] = .string("invalidated")
        case .dispatched: fields["status"] = .string("dispatched")
        case .acknowledged(let acknowledgment):
            let status: String
            let message: String
            switch acknowledgment {
            case .executed(let text): status = "executed"; message = text
            case .notExecuted(let text): status = "notExecuted"; message = text
            case .indeterminate(let text): status = "indeterminate"; message = text
            }
            fields["status"] = .string(status)
            if includeDetails { fields["message"] = .string(message) }
        }
        return .tag("receipt", fields)
    }
}
