import SBJStructuredSemantics
import Foundation

private typealias N = SBJEncodingNode

// Concrete path components use the native primitive argument shapes exactly.
// Grouped alternatives remain discovery evidence, not executable addresses.
private extension SBJResolvedKeyPath {
	var encodingNode: N {
		.array(components.map { component in
			switch component {
			case .key(let key): .string(key)
			case .ordinal(let index): .integer(index)
			}
		})
	}
}

private extension SBJResolutionComponent {
	var encodingNode: N {
		switch self {
		case .key(let key): .string(key)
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
		if !unmatchedKeys.isEmpty { fields["unmatchedKeys"] = .list(unmatchedKeys, N.string) }
		fields["complete"] = .boolean(complete)
		if let declaration {
			fields["hasValue"] = .boolean(declaration.hasValue)
			fields["valueWritable"] = .boolean(declaration.valueWritable)
			fields["optionalDepth"] = .integer(declaration.optionalDepth)
			if let type = declaration.valueType { fields["valueType"] = .string(type) }
			if let summary = declaration.valueSummary, !summary.isEmpty { fields["valueSummary"] = .string(summary) }
			if let format = declaration.valueFormat { fields["valueFormat"] = .string(format) }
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
		case .resolve(let evidence):
			// Semantics has already selected the full-match or partial tier.
			// Status describes observed key coverage only. Addressability is
			// conveyed by each candidate; completeness never proves intent.
			let status = evidence.candidates.isEmpty ? "noMatch" :
				evidence.result.matchingCandidates.isEmpty ? "partialMatch" : "fullMatch"
			return .object([
				"status": .string(status),
				"complete": .boolean(evidence.complete),
				"candidates": .array(evidence.candidates.enumerated().map {
					$0.element.encodingNode(declaration: evidence.declarations[$0.offset])
				}),
				"unrecognizedKeys": .list(evidence.unrecognizedKeys, N.string)
			])
		case .describe(let result):
			// The parent path and literal keys are sufficient. Preserve duplicate
			// occurrences and enumeration completeness; only a unique key in a
			// complete listing establishes a child address.
			var fields: [String: N] = ["path": result.path.encodingNode, "nomenclature": encodeNomenclature(result.nomenclature),
				"members": .list(result.children, N.string), "complete": .boolean(result.complete)]
			if let format = result.valueFormat { fields["valueFormat"] = .string(format) }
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
			case .unavailable: fields["projectionUnavailable"] = .boolean(true)
			case .scoped: break
			}
			if let members = result.members {
				fields["members"] = .list(members, N.string)
				fields["complete"] = .boolean(result.membersComplete == true)
				if result.ordered { fields["ordered"] = .boolean(true) }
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
