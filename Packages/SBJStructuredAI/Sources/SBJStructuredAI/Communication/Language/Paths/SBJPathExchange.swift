import SBJStructuredSemantics
import SBJStructure
import SBJLocalization

/// Only resolve accepts approximate keys. No provider arguments, encodings,
/// inference, or internal declaration/selector identifiers enter this language.
public enum SBJPathRequest: Sendable, Equatable {
	case resolve(keys: [String])
	case describe(path: SBJResolvedKeyPath)
	case read(path: SBJResolvedKeyPath)
	case write(path: SBJResolvedKeyPath, value: SBJSchemaValue)

	case transform([SBJSemanticTransformation])
	/// Signature must be an exact declared signature at the addressed receiver.
	case invoke(path: SBJResolvedKeyPath, method: String, arguments: [SBJSchemaValue])

	var exactPaths: [SBJResolvedKeyPath] {
		switch self {
		case .transform(let operations): operations.map(\.targetPath)
		default: exactPath.map { [$0] } ?? []
		}
	}

	var exactPath: SBJResolvedKeyPath? {
		switch self {
		case .resolve, .transform: nil
		case .describe(let path), .read(let path), .write(let path, _), .invoke(let path, _, _): path
		}
	}
}

private extension SBJSemanticTransformation {
	var targetPath: SBJResolvedKeyPath {
		switch self {
		case .write(let path, _), .remove(let path), .removeMember(let path, _),
			 .insert(let path, _, _), .move(let path, _, _): path
		}
	}
}

/// A receipt for the entire candidate, not independent operation receipts.
public struct SBJPathTransformationResult: Sendable, Equatable {
	public enum Outcome: String, Sendable, Equatable {
		case awaitingReview, committed, rejected, invalidated, indeterminate
	}
	public let outcome: Outcome
}

public struct SBJPathWriteResult: Sendable, Equatable {
	public enum Outcome: Sendable, Equatable {
		/// The host owns review and the exact pending candidate. The model
		/// cannot approve it or regard a proposal as a committed value.
		case awaitingReview
		/// Nil means readback unavailable; .some(.null) is an actual null value.
		case committed(value: SBJSchemaValue?)
		/// The live setter returned; physical feedback is not implied.
		case applied
		case rejected
		case invalidated
		case indeterminate
	}
	public let path: SBJResolvedKeyPath
	public let outcome: Outcome
}

/// External command lifecycle evidence. Dispatch is not acknowledgment.
public struct SBJPathCommandResult: Sendable, Equatable {
	public enum Outcome: Sendable, Equatable {
		case awaitingReview, dispatched, rejected, invalidated
		case acknowledged(SBJAICommandAcknowledgment)
	}
	public let path: SBJResolvedKeyPath
	public let outcome: Outcome
}

/// Compact logical value and child capabilities for a concrete resolved
/// address, not current feedback, operand compatibility or runtime authority.
public struct SBJResolvedDeclaration: Sendable, Equatable {
	public let valueType: String?
	public var hasValue: Bool { valueType != nil }
	public let hasChildren: Bool
	public let valueWritable: Bool
	public let optionalDepth: Int
	public let valueSummary: String?
	public let valueFormat: String?
}

private extension SBJResolvedDeclaration {
	init(node: SBJPathNavigation.Node) {
		let declaration = node.declaration
		let overlay = declaration.propertyOverlay
		let valueType = declaration.logicalValueType.map { String(describing: $0) }
		// A writable overlay's assignment meaning may differ from its
		// feedback meaning. Do not substitute the feedback summary for it.
		let summary: String?
		if let overlay {
			summary = declaration.supportsProjectedAssignment ? overlay.writeNomenclature?.summary : overlay.readNomenclature?.summary
		} else {
			summary = declaration.nomenclature?.summary
		}
		self.init(
			valueType: valueType,
			hasChildren: node.hasChildren,
			valueWritable: node.hasValue && declaration.supportsProjectedAssignment,
			optionalDepth: overlay == nil ? declaration.optionalDepth : 0,
			valueSummary: node.hasValue ? summary : nil,
			valueFormat: node.hasValue ? declaration.valueFormat : nil
		)
	}
}

/// Preserve the semantic resolver result and attach actor-derived declaration facts.
public struct SBJPathResolutionEvidence: Sendable, Equatable {
	public let result: SBJResolutionResult
	public let declarations: [Int: SBJResolvedDeclaration]
	public var candidates: [SBJResolutionCandidate] { result.candidates }
	public var complete: Bool { result.complete }
	public var unrecognizedKeys: [String] { result.unrecognizedKeys }

	public init(_ result: SBJResolutionResult, declarations: [Int: SBJResolvedDeclaration] = [:]) {
		self.result = result; self.declarations = declarations
	}
	public init(candidates: [SBJResolutionCandidate], unrecognizedKeys: [String], searchComplete: Bool) {
		self.init(.init(candidates: candidates, unrecognizedKeys: unrecognizedKeys, searchComplete: searchComplete))
	}
}

extension SBJPathResolutionEvidence {
	init(_ result: SBJResolutionResult, navigation: SBJPathNavigation) {
		var declarations: [Int: SBJResolvedDeclaration] = [:]
		for (index, candidate) in result.candidates.enumerated() where candidate.resolved {
			let keys = candidate.path.compactMap { component -> String? in
				if case .key(let key) = component { return key }; return nil
			}
			guard keys.count == candidate.path.count,
				  let node = try? navigation.locate(.init(keys: keys)), node.enumCase == nil else { continue }
			declarations[index] = .init(node: node)
		}
		self.init(result, declarations: declarations)
	}
}

/// Only the Schema Actor supplies these results. Representation and provider
/// adapters must not synthesize successful execution evidence.
public enum SBJPathResponse: Sendable, Equatable {
	case resolve(SBJPathResolutionEvidence)
	case describe(SBJPathDescription)
	case read(SBJScopedPathReadResult)
	case write(SBJPathWriteResult)
	case transform(SBJPathTransformationResult)
	case invoke(SBJPathCommandResult)
	case failure(SBJPathFailure)
}

/// Independent logical value and immediate membership evidence.
public struct SBJScopedPathReadResult: Sendable, Equatable {
	public enum Content: Sendable, Equatable {
		case value(SBJSchemaValue)
		case state(SBJRuntimeState)
		case unavailable
		case scoped
	}
	public let path: SBJResolvedKeyPath
	public let content: Content
	public let members: [String]?
	public let membersComplete: Bool?
	public let ordered: Bool

	public init(
		path: SBJResolvedKeyPath,
		content: Content,
		members: [String]? = nil,
		membersComplete: Bool? = nil,
		ordered: Bool = false
	) {
		self.path = path
		self.content = content
		self.members = members
		self.membersComplete = members.map { _ in membersComplete ?? false }
		self.ordered = members != nil && ordered
	}
}
