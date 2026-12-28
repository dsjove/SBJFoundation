import SBJLocalization
import Foundation

/// Local assignment either replaces the current value or has already mutated a
/// reference reachable from it. Only the former requires ancestor writeback.
public enum SBJStructuralMutationApplication {
	case replacement(Any)
	case referenceMutation
}

/// An implementation detail shared by structured models and supported containers.
/// This is a local value operation, not a rollback guarantee. Reference members
/// and side-effecting setters require an explicit isolation contract.
public protocol SBJStructuralMutationNode {
	func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any
	func sbjApplyingStructuralValue(at location: ArraySlice<String>, with replacement: Any,
									ownerWritable: Bool) throws -> SBJStructuralMutationApplication
}

public extension SBJStructuralMutationNode {
	/// Existing custom nodes retain their replacement-only contract.
	func sbjApplyingStructuralValue(at location: ArraySlice<String>, with replacement: Any,
									ownerWritable: Bool) throws -> SBJStructuralMutationApplication {
		guard ownerWritable else { throw SBJStructuralMutationError.immutableProperty }
		return .replacement(try sbjReplacingStructuralValue(at: location, with: replacement))
	}
}

public enum SBJStructuralMutationError: Error, Equatable {
	case invalidLocation
	case immutableProperty
	case typeMismatch
	case unsupportedContainer
	case collectionCollision
}

/// Apply a resolved *current location*, never an unresolved or approximate key path.
/// The caller must resolve identity and guard positional revisions first.
public enum SBJStructuralMutation {
	public static func replacing<Value>(
		_ current: Value,
		at location: ArraySlice<String>,
		with replacement: Any
	) throws -> Value {
		switch try applying(current, at: location, with: replacement, ownerWritable: true) {
		case .referenceMutation:
			return current
		case .replacement(let next):
			guard let typed = next as? Value else { throw SBJStructuralMutationError.typeMismatch }
			return typed
		}
	}

	fileprivate static func applying<Value>(
		_ current: Value, at location: ArraySlice<String>, with replacement: Any, ownerWritable: Bool
	) throws -> SBJStructuralMutationApplication {
		if location.isEmpty {
			guard ownerWritable else { throw SBJStructuralMutationError.immutableProperty }
			guard let typed = replacement as? Value else { throw SBJStructuralMutationError.typeMismatch }
			return .replacement(typed as Any)
		}
		guard let node = current as? any SBJStructuralMutationNode else {
			throw SBJStructuralMutationError.unsupportedContainer
		}
		return try node.sbjApplyingStructuralValue(at: location, with: replacement, ownerWritable: ownerWritable)
	}
}

public extension SBJMutableStructure {
	func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
		try SBJStructuralMutation.replacing(self, at: location, with: replacement)
	}

	func sbjApplyingStructuralValue(at location: ArraySlice<String>, with replacement: Any,
									ownerWritable: Bool) throws -> SBJStructuralMutationApplication {
		guard let head = location.first, head.hasPrefix("field:"),
			  let ordinal = Int(head.dropFirst("field:".count)),
			  Self.sbjProperties.indices.contains(ordinal) else {
			throw SBJStructuralMutationError.invalidLocation
		}
		let metadata = Self.sbjProperties[ordinal]
		let writable = metadata.assignment.canAssign(ownerWritable: ownerWritable)
		if location.count == 1 && !writable { throw SBJStructuralMutationError.immutableProperty }
		let old = metadata.value(in: self)
		switch try SBJStructuralMutation.applying(old, at: location.dropFirst(), with: replacement, ownerWritable: writable) {
		case .referenceMutation:
			return .referenceMutation
		case .replacement(let next):
			guard writable, let property = metadata.mutableProperty() else {
				throw SBJStructuralMutationError.immutableProperty
			}
			var copy = self
			guard property.setValue(next, in: &copy) else { throw SBJStructuralMutationError.typeMismatch }
			return metadata.assignment == .referenceWritable ? .referenceMutation : .replacement(copy)
		}
	}
}

extension Optional: SBJStructuralMutationNode {
	public func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
		try SBJStructuralMutation.replacing(self, at: location, with: replacement) as Any
	}

	public func sbjApplyingStructuralValue(at location: ArraySlice<String>, with replacement: Any,
										   ownerWritable: Bool) throws -> SBJStructuralMutationApplication {
		guard let wrapped = self else { throw SBJStructuralMutationError.invalidLocation }
		let remaining = location.first == "optional:member" ? location.dropFirst() : location
		switch try SBJStructuralMutation.applying(wrapped, at: remaining, with: replacement, ownerWritable: ownerWritable) {
		case .referenceMutation:
			return .referenceMutation
		case .replacement(let next):
			guard let typed = next as? Wrapped else { throw SBJStructuralMutationError.typeMismatch }
			return .replacement(Optional.some(typed) as Any)
		}
	}
}

extension Array: SBJStructuralMutationNode {
	public func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
		try SBJStructuralMutation.replacing(self, at: location, with: replacement)
	}

	public func sbjApplyingStructuralValue(at location: ArraySlice<String>, with replacement: Any,
										   ownerWritable: Bool) throws -> SBJStructuralMutationApplication {
		guard let head = location.first, head.hasPrefix("index:"),
			  let index = Int(head.dropFirst("index:".count)), indices.contains(index) else {
			throw SBJStructuralMutationError.invalidLocation
		}
		switch try SBJStructuralMutation.applying(self[index], at: location.dropFirst(), with: replacement, ownerWritable: ownerWritable) {
		case .referenceMutation:
			return .referenceMutation
		case .replacement(let next):
			guard let typed = next as? Element else { throw SBJStructuralMutationError.typeMismatch }
			var copy = self
			copy[index] = typed
			return .replacement(copy)
		}
	}
}

extension Dictionary: SBJStructuralMutationNode {
	public func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
		try SBJStructuralMutation.replacing(self, at: location, with: replacement)
	}

	public func sbjApplyingStructuralValue(at location: ArraySlice<String>, with replacement: Any,
										   ownerWritable: Bool) throws -> SBJStructuralMutationApplication {
		guard let head = location.first,
			  let key = keys.first(where: { "key:\(String(reflecting: $0))" == head }),
			  let current = self[key] else { throw SBJStructuralMutationError.invalidLocation }
		switch try SBJStructuralMutation.applying(current, at: location.dropFirst(), with: replacement, ownerWritable: ownerWritable) {
		case .referenceMutation:
			return .referenceMutation
		case .replacement(let next):
			guard let typed = next as? Value else { throw SBJStructuralMutationError.typeMismatch }
			var copy = self
			copy[key] = typed
			return .replacement(copy)
		}
	}
}

extension Set: SBJStructuralMutationNode {
	public func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
		try SBJStructuralMutation.replacing(self, at: location, with: replacement)
	}

	public func sbjApplyingStructuralValue(at location: ArraySlice<String>, with replacement: Any,
										   ownerWritable: Bool) throws -> SBJStructuralMutationApplication {
		guard let head = location.first,
			  let current = first(where: {
				  "item:\(String(reflecting: type(of: $0))):\(String(reflecting: $0))" == head
			  }) else { throw SBJStructuralMutationError.invalidLocation }
		switch try SBJStructuralMutation.applying(current, at: location.dropFirst(), with: replacement, ownerWritable: ownerWritable) {
		case .referenceMutation:
			return .referenceMutation
		case .replacement(let next):
			guard let typed = next as? Element else { throw SBJStructuralMutationError.typeMismatch }
			var copy = self
			guard copy.sbjReplace(current, with: typed) else { throw SBJStructuralMutationError.collectionCollision }
			return .replacement(copy)
		}
	}
}

public extension SBJStructuredEnum {
	func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
		try SBJStructuralMutation.replacing(self, at: location, with: replacement)
	}

	func sbjApplyingStructuralValue(at location: ArraySlice<String>, with replacement: Any,
									ownerWritable: Bool) throws -> SBJStructuralMutationApplication {
		guard let active = Self.sbjAssociatedCases.first(where: { $0.matches(self) }),
			  location.first == "case:\(active.sourceName)",
			  let component = location.dropFirst().first, component.hasPrefix("associated:"),
			  let ordinal = Int(component.dropFirst("associated:".count)),
			  active.associatedValues.indices.contains(ordinal) else {
			throw SBJStructuralMutationError.invalidLocation
		}
		let visitor = SBJAssociatedMutationVisitor(root: self, location: location.dropFirst(2),
												  replacement: replacement, ownerWritable: ownerWritable)
		active.associatedValues[ordinal].visit(visitor)
		return try visitor.result.get()
	}
}

private final class SBJAssociatedMutationVisitor<Root>: SBJTypedAssociatedValueVisitor {
	let root: Root
	let location: ArraySlice<String>
	let replacement: Any
	let ownerWritable: Bool
	var result: Result<SBJStructuralMutationApplication, Error> = .failure(SBJStructuralMutationError.invalidLocation)

	init(root: Root, location: ArraySlice<String>, replacement: Any, ownerWritable: Bool) {
		self.root = root
		self.location = location
		self.replacement = replacement
		self.ownerWritable = ownerWritable
	}

	func visit<Value>(
		name: String,
		get: @escaping (Root) -> Value,
		set: @escaping (inout Root, Value) -> Void
	) {
		result = Result {
			switch try SBJStructuralMutation.applying(get(root), at: location, with: replacement, ownerWritable: ownerWritable) {
			case .referenceMutation:
				return .referenceMutation
			case .replacement(let next):
				guard let typed = next as? Value else { throw SBJStructuralMutationError.typeMismatch }
				var copy = root
				set(&copy, typed)
				return .replacement(copy)
			}
		}
	}
}

// Shared isolation and validation boundary for local staging and document transactions.
extension SBJStructuralMutation {
	static func detachedCandidate<Root>(
		_ current: Root,
		isolation: SBJStructuralIsolation<Root>,
		transform: (Root) throws -> Root
	) throws -> (original: Root, candidate: Root) {
		let original = try isolation.snapshot(of: current)
		let detached = try isolation.snapshot(of: original)
		let candidate = try isolation.snapshot(of: transform(detached))
		try SBJInvariantCheck.validate(candidate, at: .root)
		return (original, candidate)
	}
}
