import SBJStructuredSemantics
import Foundation

private typealias N = SBJEncodingNode

// Concrete path components use the native argument shapes exactly.
// Grouped alternatives remain discovery evidence, not executable addresses.
private extension SBJResolvedKeyPath {
	var encodingNode: N {
		.array(components.map { component in
			switch component {
			case .key(let key): .object(["key": .string(key)])
			case .ordinal(let index): .object(["ordinal": .number(String(index))])
			}
		})
	}
}

private extension SBJResolutionComponent {
	var encodingNode: N {
		switch self {
		case .key(let key): .object(["key": .string(key)])
		case .alternatives(let keys): .object(["alternatives": .list(keys, N.string)])
		case .branches(let branches): .object(["branches": .object(branches.mapValues { .array($0.map(\.encodingNode)) })])
		}
	}
}

private extension SBJResolutionCandidate {
	func encodingNode(declaration: SBJResolvedDeclaration?) -> N {
		// Address shape, key coverage and exploration are independent facts.
		// A grouped candidate is never itself an executable address.
		let grouped = path.contains { component in
			switch component {
			case .key: false
			case .alternatives, .branches: true
			}
		}
		let addressKind = !resolved ? "notAddressable" : grouped ? "groupedAddresses" : "exactAddress"
		var fields: [String: N] = ["path": .array(path.map(\.encodingNode)), "addressKind": .string(addressKind)]
		fields["matchKind"] = .string(unmatchedKeys.isEmpty ? "allKeysMatched" : "partialMatch")
		fields["unmatchedKeys"] = .list(unmatchedKeys, N.string)
		fields["complete"] = .boolean(complete)
		if let declaration {
			fields["declaredType"] = .string(declaration.typeName)
			fields["optionalDepth"] = .integer(declaration.optionalDepth)
			fields["declaredWritable"] = .boolean(declaration.isWritable)
		}
		return .object(fields)
	}
}

extension SBJPathResponse {
	/// Provider-independent typed evidence projection; Apple constructs native
	/// GeneratedContent directly from this tree. No IDs, implicit wildcards or
	/// invented structural types enter the model-facing response.
	/// Keep completion, grouping and unmatched evidence intact if evaluating a
	/// different Apple PromptRepresentable output. Representation changes should
	/// not silently alter semantic evidence or invent a final model answer.
	var encodingNode: SBJEncodingNode {
		switch self {
		case .resolve(let result):
			var fields: [String: N] = ["candidates": .array(result.candidates.enumerated().map { $0.element.encodingNode(declaration: result.declarations[$0.offset]) }), "complete": .boolean(result.complete)]
            let full = result.result.matchingCandidates
            let usable = result.result.addressableMatchingCandidates
            let grouped = usable.contains { $0.path.contains { component in
                switch component { case .key: false; case .alternatives, .branches: true }
            } }
            let multiple = grouped || usable.count > 1
            let status: String
            if result.candidates.isEmpty {
                status = result.complete ? "noMatch" : "incompleteSearch"
            } else if full.isEmpty {
                status = "partialMatchesOnly"
            } else if usable.isEmpty {
                status = "noExecutableAddress"
            } else if multiple {
                status = "multipleAddressChoices"
            } else {
                status = "singleObservedMatchingAddress"
            }
            fields["status"] = .string(status)
            fields["searchComplete"] = .boolean(result.result.searchComplete)
            fields["expansionsComplete"] = .boolean(result.result.expansionsComplete)
            fields["multipleAddressChoices"] = .boolean(multiple)
			fields["unrecognizedKeys"] = .list(result.unrecognizedKeys, N.string)
			return .object(fields)
		case .describe(let result):
			let counts = Dictionary(grouping: result.children, by: { $0 }).mapValues(\.count)
			var fields: [String: N] = ["path": result.path.encodingNode, "nomenclature": encodeNomenclature(result.nomenclature),
				"members": .list(result.children) { key in
					var member: [String: N] = ["name": .string(key)]
					if result.complete && counts[key] == 1 {
						member["path"] = SBJResolvedKeyPath(components: result.path.components + [.key(key)]).encodingNode
					} else {
						member["addressKind"] = .string("notAddressable")
					}
					return .object(member)
				}, "complete": .boolean(result.complete)]
			if !result.methods.isEmpty {
				fields["methods"] = .list(result.methods) { method in
					var evidence: [String: N] = ["name": .string(method.name), "signature": .string(method.signature),
						"parameters": .list(method.parameters) { .object(["name": .string($0.name), "type": .string($0.typeName)]) }]
					if let summary = method.summary { evidence["summary"] = .string(summary) }
					return .object(evidence)
				}
			}
			return .object(fields)
		case .read(let result):
			var fields = ["path": result.path.encodingNode]
			switch result.content {
			case .value(let value): fields["value"] = value.toolValueNode
			case .state(let state): fields["state"] = .string(state.rawValue)
            case .scoped:
                if result.evidence?.projectionUnavailable == true {
                    fields["projectionUnavailable"] = .boolean(true)
                } else {
                    fields["scope"] = .string("atomicInteraction")
                    if let value = result.evidence?.value { fields["atomicFields"] = value.toolValueNode }
                }
            }
            if let evidence = result.evidence {
                fields["summary"] = .string(evidence.summary)
                if let members = result.projectedMembers {
                    if !members.isEmpty {
                        fields["members"] = .list(members) { member in
                            var entry: [String: N] = ["name": .string(member.name)]
                            if let summary = member.summary { entry["summary"] = .string(summary) }
                            if let path = member.path { entry["path"] = path.encodingNode }
                            else { entry["addressKind"] = .string("notAddressable") }
                            return .object(entry)
                        }
                    }
                } else if !evidence.memberSummaries.isEmpty {
                    fields["members"] = .list(evidence.memberSummaries) { member in
                        var entry: [String: N] = ["name": .string(member.name), "summary": .string(member.summary)]
                        if let relative = member.relativePath {
                            entry["path"] = SBJResolvedKeyPath(components: result.path.components + relative.components).encodingNode
                        } else {
                            entry["addressKind"] = .string("notAddressable")
                        }
                        return .object(entry)
                    }
                }
                if !evidence.unprojectedFields.isEmpty { fields["unprojectedFields"] = .object(evidence.unprojectedFields.mapValues { .string($0) }) }
                if let count = evidence.collectionCount { fields["collectionCount"] = .integer(count) }
            }
			return .object(fields)
		case .write(let result):
			var fields = ["path": result.path.encodingNode]
			switch result.outcome {
			case .awaitingReview: fields["status"] = .string("awaitingReview")
			case .committed(let value):
				fields["status"] = .string("committed")
				if let value { fields["value"] = value.toolValueNode }
			case .applied: fields["status"] = .string("applied")
			case .rejected: fields["status"] = .string("rejected")
			case .invalidated: fields["status"] = .string("invalidated")
			case .indeterminate: fields["status"] = .string("indeterminate")
			}
			return .object(fields)
		case .transform(let result):
			return .object(["status": .string(result.outcome.rawValue)])
		case .invoke(let result):
			var fields: [String: N] = ["path": result.path.encodingNode]
			switch result.outcome {
			case .awaitingReview: fields["status"] = .string("awaitingReview")
			case .dispatched: fields["status"] = .string("dispatched")
			case .rejected: fields["status"] = .string("rejected")
			case .invalidated: fields["status"] = .string("invalidated")
			case .acknowledged(let acknowledgment):
				switch acknowledgment {
				case .executed(let message): fields["status"] = .string("executed"); fields["message"] = .string(message)
				case .notExecuted(let message): fields["status"] = .string("notExecuted"); fields["message"] = .string(message)
				case .indeterminate(let message): fields["status"] = .string("indeterminate"); fields["message"] = .string(message)
				}
			}
			return .object(fields)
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
