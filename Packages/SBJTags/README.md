# SBJTags

Add consistent tagging, primary tags and ordered filtering without inventing an application-wide schema. Define your own tag and owner types; use the SwiftData/Core Data integration, Codable representation, SwiftUI editors and PDF renderables as needed.

## Example

```swift
import SBJTags
import SBJStructure

let tag = TagCodableValue(
    id: UUID(),
    name: "Reference",
    color: CodableColor(0.2, 0.4, 0.8)
)
let archive = try JSONEncoder().encode(tag)
```

## When to use it

Use reusable tagging when users can define categories and several features need ordered filtering and persistence integration. A fixed enum or simple filter may be enough for static categories. Tags do not confer authorization or validate business rules.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJTags`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [Tags.md](Documentation/Tags.md) — Tag data model and reusable tagging behavior.
- [ValueTagUsers.md](Documentation/ValueTagUsers.md) — Value-based tag assignment and consumers.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
