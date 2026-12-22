import SBJLocalization

/// Explicit host contract for detached document state. The closure must return
/// an independent logical copy, including mutable references reachable through
/// getters, setters and methods. Neither a struct nor Codable proves isolation.
/// Copies and structural getters must not perform external side effects.
public struct SBJStructuralIsolation<Root> {
    private let detach: (Root) throws -> Root

    public init(detach: @escaping (Root) throws -> Root) {
        self.detach = detach
    }

    /// Only for audited models whose entire mutable state has value semantics.
    public static var valueSemantic: Self { .init(detach: { $0 }) }

    public func snapshot(of root: Root) throws -> Root {
        let copy = try detach(root)
        // Detect a trivially aliased class root without reflecting on its fields.
        // This cannot prove that references inside a value root are detached.
        if Swift.type(of: root as Any) is AnyObject.Type,
           (root as AnyObject) === (copy as AnyObject) {
            throw SBJStructuralIsolationError.sharedReferenceRoot
        }
        return copy
    }
}

public enum SBJStructuralIsolationError: Error, Equatable {
    case sharedReferenceRoot
}

/// Model-declared execution contract, independent of Swift's `mutating` keyword.
/// A declaration is not authorization; consumers must still authorize execution.
public enum SBJStructuralMethodEffect: Sendable, Equatable {
    case unspecified
    case calculation
    case documentMutation
    case externalCommand

    public var isStageable: Bool { self == .calculation || self == .documentMutation }
}

public enum SBJStructuralExecutionError: Error, Equatable {
    case methodNotStageable
    case comparisonUnavailable
    case calculationChangedReceiver
}

public extension SBJMethodMetadata {
    /// Only explicitly classified local operations may run on a detached copy.
    /// The host must guarantee that the method performs no external effects.
    /// Arguments and returned values must not introduce shared mutable references.
    func invokingIsolated(on receiver: Root, arguments: [Any],
                          isolation: SBJStructuralIsolation<Root>) throws -> SBJMethodInvocationResult<Root> {
        let effect = definition.effect
        guard effect.isStageable else {
            throw SBJStructuralExecutionError.methodNotStageable
        }
        guard effect != .calculation || receiver is any SBJStructuralComparable else {
            throw SBJStructuralExecutionError.comparisonUnavailable
        }
        let before = try isolation.snapshot(of: receiver)
        let candidate = try isolation.snapshot(of: receiver)
        let result = try invoking(on: candidate, arguments: arguments)
        let updated = try isolation.snapshot(of: result.receiver)
        if let checkable = updated as? any SBJInvariantCheckable { try checkable.invariant(at: .root) }
        if effect == .calculation && !SBJStructuralCompare.equals(before, updated) {
            throw SBJStructuralExecutionError.calculationChangedReceiver
        }
        return .init(receiver: updated, value: result.value)
    }
}
