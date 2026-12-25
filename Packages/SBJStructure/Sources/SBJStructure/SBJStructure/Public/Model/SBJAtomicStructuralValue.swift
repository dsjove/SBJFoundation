import SBJLocalization

/// Default semantic presentation as one thing, independent of structural composition.
public protocol SBJAtomicStructuralValue {}

public extension SBJStructuralType {
    static func isAtomic(_ type: Any.Type) -> Bool {
        if case .optional(let wrapped)? = container(of: type) { return isAtomic(wrapped) }
        if container(of: type) != nil { return false }
        return type is any SBJAtomicStructuralValue.Type
            || type is any SBJStructuralPropertyOverlay.Type
            || type is any SBJStructuralScalar.Type
    }

    /// Property overrides apply to the occurrence, not to its type or descendants.
    static func isAtomic(_ type: Any.Type, override: Bool?) -> Bool {
        override ?? isAtomic(type)
    }

    static func atomicityOverride(in hints: [SBJPropertyHint], element: Bool = false) -> Bool? {
        for hint in hints {
            switch hint {
            case .fieldPresentation(let presentation) where !element: return presentation.atomic
            case .elementFieldPresentation(let presentation) where element: return presentation.atomic
            default: continue
            }
        }
        return nil
    }
}
