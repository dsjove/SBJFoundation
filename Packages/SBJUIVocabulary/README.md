# SBJUIVocabulary

Use common SwiftUI views rather than reimplementing action buttons, menus, inputs, attachments, previews and sharing for every application. Compose the same semantic vocabulary with platform-appropriate native presentation.

## Example

```swift
import SwiftUI
import SBJUIVocabulary

struct ReferenceLink: View {
    let documentationURL: URL

    var body: some View {
        SBJURLButton(url: documentationURL, title: "Documentation", style: .titleAndIcon)
    }
}
```

## When to use it

Use common controls when several screens or apps repeat the same interactions and need consistent presentation. Native SwiftUI controls may be enough for isolated features. The host supplies bindings, actions and domain-specific UX.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJUIVocabulary`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
