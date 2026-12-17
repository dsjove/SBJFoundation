# SBJStructuredEditor

Generate working SwiftUI from an annotated mutable structure instead of hand-maintaining a form for every field. Useful for testing, quick UI prototypes, and data entry over large or frequently changing structures. The host supplies the model binding and can customize presentation and construction.


Use the full generated editor for exploration or maintenance, or embed a standalone `SBJEditField` in a hand-designed screen. Its root/key-path initializer consumes the same metadata-driven constraints and control selection, so a new scalar annotation need not be repeated in every custom layout.

## Example

```swift
import SwiftUI
import SBJStructure
import SBJStructuredEditor

struct ModelEditor<Model: SBJMutableStructure>: View {
    @Binding var model: Model
    let presentation: SBJEditorPresentationModel

    var body: some View {
        SBJEditorScrollView(presentationModel: presentation) {
            SBJEditorView(value: $model, presentationModel: presentation, isolation: .valueSemantic)
        }
    }
}
```

## When to use it

Use generated editing for broad model inspection, testing, prototypes and data entry across evolving structures. A custom SwiftUI form may be better for a polished task-specific workflow. The host controls exposure and persistence.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJStructuredEditor`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [Accessibility.md](Documentation/Accessibility.md) — Generated editor accessibility behavior.
- [EditorAnnotations.md](Documentation/EditorAnnotations.md) — Annotations that select and configure editor presentation.
- [EditorConstruction.md](Documentation/EditorConstruction.md) — Editor public API construction and composition details.
- [EditorGuide.md](Documentation/EditorGuide.md) — Usage guide for generated editors.
- [TextInputPresentation.md](Documentation/TextInputPresentation.md) — Text input behavior and presentation.
- [TraversalAndRendering.md](Documentation/TraversalAndRendering.md) — Editor traversal, rendering and structural bindings.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
