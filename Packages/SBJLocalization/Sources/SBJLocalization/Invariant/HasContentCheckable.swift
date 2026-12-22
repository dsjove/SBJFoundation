import Foundation

/// A value that reports whether it contains meaningful information for a user,
/// according to its domain-specific rules. This is independent of stored state,
/// serialization, structural equivalence, and physical container emptiness.
public protocol HasContentCheckable {
	var hasContent: Bool { get }
}

extension String: HasContentCheckable {
	public var hasContent: Bool { !isEmpty }
}

extension Data: HasContentCheckable {
	public var hasContent: Bool { !isEmpty }
}

extension Optional: HasContentCheckable {
	public var hasContent: Bool {
		switch self {
		case .none: return false
		case .some(let wrapped):
			return (wrapped as? any HasContentCheckable)?.hasContent ?? true
		}
	}
}

extension Array: HasContentCheckable {
	public var hasContent: Bool {
		guard !isEmpty else { return false }
		return contains { ($0 as? any HasContentCheckable)?.hasContent ?? true }
	}
}

extension Set: HasContentCheckable {
	public var hasContent: Bool {
		guard !isEmpty else { return false }
		return contains { ($0 as? any HasContentCheckable)?.hasContent ?? true }
	}
}

extension Dictionary: HasContentCheckable {
	public var hasContent: Bool {
		values.contains { ($0 as? any HasContentCheckable)?.hasContent ?? true }
	}
}

public extension Sequence {
	var hasContent: Bool {
		var iterator = makeIterator()
		guard let first = iterator.next() else { return false }
		if let checkable = first as? any HasContentCheckable {
			if checkable.hasContent { return true }
			while let element = iterator.next() {
				if (element as? any HasContentCheckable)?.hasContent ?? true { return true }
			}
			return false
		}
		return true
	}
}

