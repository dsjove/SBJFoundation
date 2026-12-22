import Foundation
import SBJLocalization

/// Structural inspection adapters for domain-level content semantics.
public enum SBJContentCheck {
    public static func hasContent<T>(_ value: T) -> Bool {
        hasContent(value as Any)
    }

    /// Resolve explicit content behavior first, then use the structural shape.
    /// Scalars, plain enum cases, and other atomic values always have content.
    /// Structured values supply their own content contract; opaque values are present leaves.
    static func hasContent(_ value: Any) -> Bool {
        if let checkable = value as? any HasContentCheckable {
            return checkable.hasContent
        }

        if value is any SBJEnumCaseIdentifiable { return true }
        if let container = value as? any SBJStructuralValueContainer {
            return container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).contains { hasContent($0.value) }
        }
        // Opaque values have presence but no inspectable children.
        return true
    }

    /// Returns `true` when `value` or one of its recursively inspectable children
    /// represents empty content. This is structural model inspection and has no
    /// dependency on SwiftUI or the SBJ editor.
    ///
    /// The optional `treatingAsLeaf` predicate lets a consumer stop traversal at
    /// application-defined atomic types. The generic editor uses this to preserve
    /// custom-editor boundaries; logging and other non-editor callers normally use
    /// the default and inspect the complete structural value tree.
    public static func containsEmptyContent<T>(
        _ value: T,
        treatingAsLeaf: (Any.Type) -> Bool = { _ in false }
    ) -> Bool {
        containsEmptyContent(value as Any, treatingAsLeaf: treatingAsLeaf)
    }

    static func containsEmptyContent(
        _ value: Any,
        treatingAsLeaf: (Any.Type) -> Bool
    ) -> Bool {
        if let checkable = value as? any HasContentCheckable {
            if !checkable.hasContent { return true }
        } else if value is any SBJStructured || value is any SBJStructuredEnum {
            // Structural discovery alone does not authorize content traversal.
            return false
        }

        if SBJStructuralType.isAtomic(Swift.type(of: value)) || treatingAsLeaf(Swift.type(of: value)) {
            return false
        }

        if let structured = value as? any SBJStructured {
            return structured.sbjContainsEmptyContent(treatingAsLeaf: treatingAsLeaf)
        }

        if let associated = value as? any SBJStructuredEnum {
            return associated.sbjActiveAssociatedChildren().contains {
                containsEmptyContent($0.value, treatingAsLeaf: treatingAsLeaf)
            }
        }
        if let container = value as? any SBJStructuralValueContainer {
            if SBJStructuralType.optionalPresence(of: value) == .notSet { return true }
            return container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).contains {
                containsEmptyContent($0.value, treatingAsLeaf: treatingAsLeaf)
            }
        }
        // Opaque values are leaves. No reflected properties become editor fields.
        return false
    }
}
