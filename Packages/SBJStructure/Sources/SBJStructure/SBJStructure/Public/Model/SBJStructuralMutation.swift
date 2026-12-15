import SBJLocalization
import Foundation

/// An implementation detail shared by structured models and supported containers.
/// This is a local value operation, not a rollback guarantee. Reference members
/// and side-effecting setters require an explicit isolation contract.
public protocol SBJStructuralMutationNode {
    func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any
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
        _ current: Value, at location: ArraySlice<String>, with replacement: Any
    ) throws -> Value {
        if location.isEmpty {
            guard let typed = replacement as? Value else { throw SBJStructuralMutationError.typeMismatch }
            return typed
        }
        guard let node = current as? any SBJStructuralMutationNode else {
            throw SBJStructuralMutationError.unsupportedContainer
        }
        guard let value = try node.sbjReplacingStructuralValue(at: location, with: replacement) as? Value else {
            throw SBJStructuralMutationError.typeMismatch
        }
        return value
    }
}

public extension SBJMutableStructure {
    func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
        guard let head = location.first, head.hasPrefix("field:"),
              let ordinal = Int(head.dropFirst("field:".count)),
              Self.sbjProperties.indices.contains(ordinal) else {
            throw SBJStructuralMutationError.invalidLocation
        }
        let name = Self.sbjProperties[ordinal].sourceName
        let writable = Self._sbjWritableSourceNames()
        guard writable.contains(name),
              let property = Self.sbjMutableProperties.first(where: {
                  ($0.structuralMetadata.sourceName) == name
              }) else {
            throw SBJStructuralMutationError.immutableProperty
        }
        let old = property.value(in: self)
        let next = try SBJStructuralMutation.replacing(old, at: location.dropFirst(), with: replacement)
        var copy = self
        guard property.setValue(next, in: &copy) else { throw SBJStructuralMutationError.typeMismatch }
        return copy
    }
}

extension Optional: SBJStructuralMutationNode {
    public func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
        guard let wrapped = self else { throw SBJStructuralMutationError.invalidLocation }
        let remaining = location.first == "optional:member" ? location.dropFirst() : location
        let next: Wrapped = try SBJStructuralMutation.replacing(wrapped, at: remaining, with: replacement)
        return Optional.some(next) as Any
    }
}

extension Array: SBJStructuralMutationNode {
    public func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
        guard let head = location.first, head.hasPrefix("index:"),
              let index = Int(head.dropFirst("index:".count)), indices.contains(index) else {
            throw SBJStructuralMutationError.invalidLocation
        }
        var copy = self
        copy[index] = try SBJStructuralMutation.replacing(copy[index], at: location.dropFirst(), with: replacement)
        return copy
    }
}

extension Dictionary: SBJStructuralMutationNode {
    public func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
        guard let head = location.first,
              let key = keys.first(where: { "key:\(String(reflecting: $0))" == head }),
              let current = self[key] else { throw SBJStructuralMutationError.invalidLocation }
        var copy = self
        copy[key] = try SBJStructuralMutation.replacing(current, at: location.dropFirst(), with: replacement)
        return copy
    }
}

extension Set: SBJStructuralMutationNode {
    public func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
        guard let head = location.first,
              let current = first(where: {
                  "item:\(String(reflecting: type(of: $0))):\(String(reflecting: $0))" == head
              }) else { throw SBJStructuralMutationError.invalidLocation }
        let updated: Element = try SBJStructuralMutation.replacing(current, at: location.dropFirst(), with: replacement)
        var copy = self
        guard copy.sbjReplace(current, with: updated) else { throw SBJStructuralMutationError.collectionCollision }
        return copy
    }
}

public extension SBJStructuredEnum {
    func sbjReplacingStructuralValue(at location: ArraySlice<String>, with replacement: Any) throws -> Any {
        guard let active = Self.sbjAssociatedCases.first(where: { $0.matches(self) }),
              location.first == "case:\(active.sourceName)",
              let component = location.dropFirst().first, component.hasPrefix("associated:"),
              let ordinal = Int(component.dropFirst("associated:".count)),
              active.associatedValues.indices.contains(ordinal) else {
            throw SBJStructuralMutationError.invalidLocation
        }
        let visitor = SBJAssociatedMutationVisitor(root: self, location: location.dropFirst(2), replacement: replacement)
        active.associatedValues[ordinal].visit(visitor)
        return try visitor.result.get()
    }
}

private final class SBJAssociatedMutationVisitor<Root>: SBJTypedAssociatedValueVisitor {
    let root: Root
    let location: ArraySlice<String>
    let replacement: Any
    var result: Result<Root, Error> = .failure(SBJStructuralMutationError.invalidLocation)

    init(root: Root, location: ArraySlice<String>, replacement: Any) {
        self.root = root
        self.location = location
        self.replacement = replacement
    }

    func visit<Value>(name: String, get: @escaping (Root) -> Value, set: @escaping (inout Root, Value) -> Void) {
        result = Result {
            let next = try SBJStructuralMutation.replacing(get(root), at: location, with: replacement)
            var copy = root
            set(&copy, next)
            return copy
        }
    }
}

// Shared isolation and validation boundary for local staging and document transactions.
extension SBJStructuralMutation {
    static func detachedCandidate<Root>(
        _ current: Root, isolation: SBJStructuralIsolation<Root>,
        transform: (Root) throws -> Root
    ) throws -> (original: Root, candidate: Root) {
        let original = try isolation.snapshot(of: current)
        let detached = try isolation.snapshot(of: original)
        let candidate = try isolation.snapshot(of: transform(detached))
        try SBJInvariantCheck.validate(candidate, at: .root)
        return (original, candidate)
    }
}
