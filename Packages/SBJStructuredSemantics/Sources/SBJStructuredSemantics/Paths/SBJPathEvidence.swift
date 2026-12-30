import SBJLocalization

/// An exact semantic path is a claim,
/// not a proof of identity, freshness, uniqueness, or authorization.
public struct SBJResolvedKeyPath: Sendable, Equatable, Hashable {
	public let components: [SBJSemanticMemberReference]

	/// Exact literal keys, only when every component is a key.
	public var literalKeys: [String]? {
		var result: [String] = []
		for component in components {
			guard case .key(let key) = component else { return nil }
			result.append(key)
		}
		return result
	}

	/// Compatibility projection for existing literal-only consumers.
	/// For mixed paths this is display evidence, not an executable address.
	/// Use components for lossless path composition and literalKeys to test
	/// whether a legacy literal-key representation is available.
	public var keys: [String] {
		components.map { component in
			switch component {
			case .key(let key): return key
			case .ordinal(let ordinal): return "[ordinal: \(ordinal)]"
			}
		}
	}

	public init(keys: [String]) { components = keys.map { .key($0) } }
	public init(components: [SBJSemanticMemberReference]) { self.components = components }
}

/// A grouped path is evidence, not an executable address. Branch entries
/// consume their key followed by their dependent subpath; the common suffix
/// of the enclosing sequence follows that subpath.
public indirect enum SBJResolutionComponent: Sendable, Equatable {
	case key(String)
	case alternatives([String])
	case branches([String: [Self]])

	fileprivate var isValid: Bool {
		switch self {
		case .key: true
		case .alternatives(let keys): !keys.isEmpty && Set(keys).count == keys.count
		case .branches(let branches): !branches.isEmpty && branches.values.allSatisfy { $0.allSatisfy(\.isValid) }
		}
	}
}

public enum SBJResolutionContractError: Error, Equatable {
	case invalidWeight
	case invalidPathAlternatives
}

public struct SBJResolutionCandidate: Sendable, Equatable {
	public let path: [SBJResolutionComponent]
	/// Normalized structural match quality, not probability of user intent.
	public let weight: Double
	/// Unmatched occurrences in input order, retaining duplicates.
	public let unmatchedKeys: [String]
	/// Every disclosed concrete alternative was addressable in the observed
	/// state. This says nothing about whether it answers the User's request.
	public let resolved: Bool
	/// False if additional alternatives may have been omitted.
	public let complete: Bool

	public init(
		path: [SBJResolutionComponent],
		weight: Double,
		unmatchedKeys: [String],
		resolved: Bool,
		complete: Bool
	) throws {
		guard weight.isFinite, (0...1).contains(weight) else { throw SBJResolutionContractError.invalidWeight }
		guard path.allSatisfy(\.isValid) else { throw SBJResolutionContractError.invalidPathAlternatives }
		self.path = path
		self.weight = weight
		self.unmatchedKeys = unmatchedKeys
		self.resolved = resolved
		self.complete = complete
	}

	/// Structural membership in the disclosed candidate, without generating a
	/// Cartesian product. This is not validation against the current value.
	public func containsResolvedPath(_ address: SBJResolvedKeyPath) -> Bool {
		guard resolved, let keys = address.literalKeys else { return false }
		var index = 0
		func consume(_ components: [SBJResolutionComponent]) -> Bool {
			for component in components {
				guard index < keys.count else { return false }
				let key = keys[index]
				index += 1
				switch component {
				case .key(let expected):
					guard key == expected else { return false }
				case .alternatives(let keys):
					guard keys.contains(key) else { return false }
				case .branches(let branches):
					guard let branch = branches[key], consume(branch) else { return false }
				}
			}
			return true
		}
		return consume(path) && index == keys.count
	}
}

public struct SBJResolutionResult: Sendable, Equatable {
	/// The resolver supplies ranked order. Do not re-sort by weight alone:
	/// coverage tiers precede relative scores.
	public let candidates: [SBJResolutionCandidate]
	/// Occurrences not recognized in the explored search space. Definitive
	/// absence is established only when complete is true.
	public let unrecognizedKeys: [String]
	/// Whether traversal and disclosure of the selected match tier were
	/// exhaustive. Omitting partial matches when full matches are available
	/// is intentional selection, not an incomplete search.
	public let searchComplete: Bool
	/// Whether all disclosed candidate expansions are complete.
	public var expansionsComplete: Bool { candidates.allSatisfy(\.complete) }
	/// Compatibility aggregate; not a statement about match quality.
	public var complete: Bool { searchComplete && expansionsComplete }

	public var matchingCandidates: [SBJResolutionCandidate] { candidates.filter { $0.unmatchedKeys.isEmpty } }
	public var addressableMatchingCandidates: [SBJResolutionCandidate] { matchingCandidates.filter(\.resolved) }

	public init(
		candidates: [SBJResolutionCandidate],
		unrecognizedKeys: [String],
		searchComplete: Bool
	) {
		self.candidates = candidates
		self.unrecognizedKeys = unrecognizedKeys
		self.searchComplete = searchComplete
	}
}

/// Declared method evidence at an exact receiver; never an execution token.
public struct SBJPathMethodDescription: Sendable, Equatable {
	public struct Parameter: Sendable, Equatable {
		public let name: String
		public let typeName: String
	}

	/// A literal signature to reuse, not a string to parse as Swift source.
	public let signature: String
	public let name: String
	public let parameters: [Parameter]
	public let summary: String?

	public init(_ method: SBJStructuralSemanticMethod) {
		let definition = method.definition
		let identifier = definition.identifier
		name = definition.primaryName
		let arguments = identifier.parameters.map { ($0.label ?? "_") + ": " + $0.typeName }.joined(separator: ", ")
		signature = name + "(" + arguments + ") -> " + identifier.returnTypeName
		parameters = definition.parameters.map {
			.init(name: $0.primaryName, typeName: String(describing: $0.valueType))
		}
		summary = definition.nomenclature.summary
	}
}

public struct SBJPathDescription: Sendable, Equatable {
	public let path: SBJResolvedKeyPath
	public let nomenclature: SBJNomenclature
	public let children: [String]
	public let complete: Bool
	/// Declared direct value and child capability, independent of enumeration.
	public let hasValue: Bool
	public let hasChildren: Bool
	public let valueTypeName: String?
	public let valueFormat: String?
	public let isAtomic: Bool
	/// Omitted for description without method disclosure.
	public let methods: [SBJPathMethodDescription]

	public init(
		path: SBJResolvedKeyPath,
		nomenclature: SBJNomenclature,
		children: [String],
		complete: Bool,
		methods: [SBJPathMethodDescription] = [],
		hasValue: Bool = false,
		hasChildren: Bool? = nil,
		valueTypeName: String? = nil,
		valueFormat: String? = nil,
		isAtomic: Bool = false
	) {
		self.path = path
		// Describe only the addressed node, not subordinate nomenclature trees.
		self.nomenclature = .init(title: nomenclature.title, semanticType: nomenclature.semanticType, summary: nomenclature.summary,
								  details: nomenclature.details, aliases: nomenclature.aliases,
								  symbol: nomenclature.symbol, accessibilityLabel: nomenclature.accessibilityLabel,
								  accessibilityHint: nomenclature.accessibilityHint, children: [:])
		self.children = children
		self.complete = complete
		self.methods = methods
		self.hasValue = hasValue
		self.hasChildren = hasChildren ?? !children.isEmpty
		self.valueTypeName = valueTypeName
		self.valueFormat = valueFormat
		self.isAtomic = isAtomic
	}
}

public struct SBJPathReadResult: Sendable, Equatable {
	public enum Content: Sendable, Equatable {
		case value(SBJSchemaValue)
		case state(SBJRuntimeState)
	}
	public let path: SBJResolvedKeyPath
	public let content: Content

	public init(path: SBJResolvedKeyPath, content: Content) {
		self.path = path
		self.content = content
	}
}

public struct SBJPathValidationIssue: Sendable, Equatable {
	public let path: SBJResolvedKeyPath?
	public let code: String
	public let description: String

	public init(
		path: SBJResolvedKeyPath?,
		code: String,
		description: String
	) {
		self.path = path
		self.code = code
		self.description = description
	}
}

/// Typed failures do not substitute a candidate or substitute internal structural identities.
/// A nil path means a request-wide failure (for example, a resolve budget).
public struct SBJPathFailure: Error, Sendable, Equatable {
	public enum Reason: Error, Sendable, Equatable {
		case invalidPath
		case ambiguousPath
		case stalePath
		case unavailable
		case runtimeState(SBJRuntimeState)
		case unsupportedOperation
		case unauthorized
		case invalidValue(expectedType: String)
		case validationFailed([SBJPathValidationIssue])
		case resourceLimit
		case notImplemented
	}
	public let path: SBJResolvedKeyPath?
	public let reason: Reason

	public init(path: SBJResolvedKeyPath?, reason: Reason) {
		self.path = path
		self.reason = reason
	}
}

