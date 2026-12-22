/// A value with independently defined domain validity rules.
/// Validation is explicit and does not imply content or comparison semantics.
public protocol SBJInvariantCheckable {
	func invariant(at keyPath: SBJValidationKeyPath) throws
}

public extension SBJInvariantCheckable {
	func invariant(at keyPath: SBJValidationKeyPath) throws {}

	func invariant<Root>(at keyPath: KeyPath<Root, Self>) throws {
		try invariant(at: SBJValidationKeyPath(keyPath))
	}

	/// Runs invariant validation in debug builds and compiles to a no-op in production.
	/// This is intended for client-side invariant probes that should have no release cost.
	@inline(__always)
	func debugInvariant(at keyPath: SBJValidationKeyPath = .root) throws {
#if DEBUG
		try invariant(at: keyPath)
#endif
	}

	/// Key-path convenience overload for debug-only invariant validation.
	@inline(__always)
	func debugInvariant<Root>(at keyPath: KeyPath<Root, Self>) throws {
#if DEBUG
		try invariant(at: SBJValidationKeyPath(keyPath))
#endif
	}
}

extension Optional: SBJInvariantCheckable {
	public func invariant(at keyPath: SBJValidationKeyPath) throws {
		guard case .some(let wrapped) = self,
			  let checkable = wrapped as? any SBJInvariantCheckable else { return }
		try checkable.invariant(at: keyPath)
	}
}

extension Array: SBJInvariantCheckable {
	public func invariant(at keyPath: SBJValidationKeyPath) throws {
		for (index, element) in enumerated() {
			if let checkable = element as? any SBJInvariantCheckable {
				try checkable.invariant(at: keyPath.appending(index: index))
			}
		}
	}
}

extension Set: SBJInvariantCheckable {
	public func invariant(at keyPath: SBJValidationKeyPath) throws {
		for element in self {
			if let checkable = element as? any SBJInvariantCheckable {
				try checkable.invariant(at: keyPath.appending(element: element))
			}
		}
	}
}

extension Dictionary: SBJInvariantCheckable {
	public func invariant(at keyPath: SBJValidationKeyPath) throws {
		for (key, value) in self {
			if let checkable = value as? any SBJInvariantCheckable {
				try checkable.invariant(at: keyPath.appending(key: key))
			}
		}
	}
}

