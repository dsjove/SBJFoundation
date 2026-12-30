import SBJLocalization

/// Default presentation of a compound or scalar value as a whole.
/// Its components remain structurally accessible. Atomicity does not declare
/// a separate logical value type or an overlay's read and write accessors.
public protocol SBJAtomicStructuralValue {}

public extension SBJStructuralType {
    static func isAtomic(_ type: Any.Type) -> Bool {
        if case .optional(let wrapped)? = container(of: type) { return isAtomic(wrapped) }
        if container(of: type) != nil { return false }
        return type is any SBJAtomicStructuralValue.Type
            || type is any SBJStructuralScalar.Type
            || type is any SBJStructuralStringScalar.Type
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
