import SBJStructuredSemantics
import Foundation

private typealias N = SBJEncodingNode

private extension SBJResolvedKeyPath {
    var encodingNode: N {
        .array(components.map { component in
            switch component {
            case .key(let key): .string(key)
            case .ordinal(let index): .object(["ordinal": .number(String(index))])
            }
        })
    }
}

private extension SBJResolutionComponent {
    var encodingNode: N {
        switch self {
        case .key(let key): .string(key)
        case .alternatives(let keys): .list(keys, N.string)
        case .branches(let branches): .object(branches.mapValues { .array($0.map(\.encodingNode)) })
        }
    }
}

private extension SBJResolutionCandidate {
    var encodingNode: N {
        var fields: [String: N] = ["path": .array(path.map(\.encodingNode)), "weight": .number(String(weight)), "resolved": .boolean(resolved)]
        if !unmatchedKeys.isEmpty { fields["unmatchedKeys"] = .list(unmatchedKeys, N.string) }
        if !complete { fields["complete"] = .boolean(false) }
        return .object(fields)
    }
}

extension SBJPathResponse {
    /// Provider-independent evidence tree; the structural encoder owns YAML
    /// representation and transport bounds. No IDs, implicit wildcards or
    /// stringified structural types enter the model-facing response.
	/// Keep completion, grouping and unmatched evidence intact if evaluating a
	/// different Apple PromptRepresentable output. Representation changes should
	/// not silently alter semantic evidence or invent a final model answer.
    var encodingNode: SBJEncodingNode {
        switch self {
        case .resolve(let result):
            var fields: [String: N] = ["candidates": .array(result.candidates.map(\.encodingNode)), "complete": .boolean(result.complete)]
            if !result.unrecognizedKeys.isEmpty { fields["unrecognizedKeys"] = .list(result.unrecognizedKeys, N.string) }
            return .object(fields)
        case .describe(let result):
            return .object(["path": result.path.encodingNode, "nomenclature": encodeNomenclature(result.nomenclature),
                            "children": .list(result.children, N.string), "complete": .boolean(result.complete)])
        case .read(let result):
            var fields = ["path": result.path.encodingNode]
            switch result.content {
            case .value(let value): fields["value"] = value.encodingNode
            case .state(let state): fields["state"] = .string(state.rawValue)
            }
            return .object(fields)
        case .write(let result):
            var fields = ["path": result.path.encodingNode]
            switch result.outcome {
            case .awaitingReview: fields["status"] = .string("awaitingReview")
            case .committed(let value):
                fields["status"] = .string("committed")
                if let value { fields["value"] = value.encodingNode }
            case .rejected: fields["status"] = .string("rejected")
            case .invalidated: fields["status"] = .string("invalidated")
            case .indeterminate: fields["status"] = .string("indeterminate")
            }
            return .object(fields)
        case .transform(let result):
            return .object(["status": .string(result.outcome.rawValue)])
        case .failure(let failure):
            var fields: [String: N] = ["status": .string("failure")]
            if let path = failure.path { fields["path"] = path.encodingNode }
            let code: String
            switch failure.reason {
            case .invalidPath: code = "invalidPath"
            case .ambiguousPath: code = "ambiguousPath"
            case .stalePath: code = "stalePath"
            case .unavailable: code = "unavailable"
            case .runtimeState(let state):
                code = "runtimeState"; fields["state"] = .string(state.rawValue)
            case .unsupportedOperation: code = "unsupportedOperation"
            case .unauthorized: code = "unauthorized"
            case .invalidValue(let expectedType):
                code = "invalidValue"; fields["expectedType"] = .string(expectedType)
            case .validationFailed(let issues):
                code = "validationFailed"
                fields["issues"] = .list(issues) { issue in
                    var entry: [String: N] = ["code": .string(issue.code), "description": .string(issue.description)]
                    if let path = issue.path { entry["path"] = path.encodingNode }
                    return .object(entry)
                }
            case .resourceLimit: code = "resourceLimit"
            case .notImplemented: code = "notImplemented"
            }
            fields["reason"] = .string(code)
            return .object(fields)
        }
    }
}
