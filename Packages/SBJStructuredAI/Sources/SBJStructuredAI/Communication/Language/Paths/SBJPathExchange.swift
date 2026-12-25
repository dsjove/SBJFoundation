import SBJStructuredSemantics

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

/// Compact declaration facts for a concrete resolved address, not runtime authority.
public struct SBJResolvedDeclaration: Sendable, Equatable {
	public let typeName: String
	public let optionalDepth: Int
	public let isWritable: Bool
	public let isAtomic: Bool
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
			let declaration = node.declaration
			declarations[index] = .init(typeName: declaration.propertyOverlay == nil ? declaration.typeName : String(describing: declaration.projectedValueType), optionalDepth: declaration.propertyOverlay == nil ? declaration.optionalDepth : 0, isWritable: declaration.supportsProjectedAssignment, isAtomic: declaration.isAtomic)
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

/// Provider-independent read receipt. A scoped value is not a full structural projection.
public struct SBJScopedPathReadResult: Sendable, Equatable {
 public enum Content: Sendable, Equatable {
  case value(SBJSchemaValue)
  case state(SBJRuntimeState)
  case scoped
 }
 public let path: SBJResolvedKeyPath
 public let content: Content
 public struct Member: Sendable, Equatable {
  public let name: String
  public let summary: String?
  public let path: SBJResolvedKeyPath?
 }
 public let evidence: SBJSemanticReadEvidence?
 public let projectedMembers: [Member]?
 public init(path: SBJResolvedKeyPath, content: Content, evidence: SBJSemanticReadEvidence? = nil, projectedMembers: [Member]? = nil) {
  self.path = path; self.content = content; self.evidence = evidence; self.projectedMembers = projectedMembers
 }
}
