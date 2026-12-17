# SBJFileResources

Avoid repeating Foundation file-handling boilerplate: checked FileWrapper access, resource references, filename collision candidates, attachment contracts, bookmarks and security-scoped permissions. Use these primitives independently of the document persistence or UI layers.


The package also provides `DefaultsStorage` for shared typed preferences handling, distinct from document persistence.

## Example

```swift
import Foundation
import SBJFileResources

func readBytes(_ wrapper: FileWrapper) throws -> Data {
    try wrapper.sbjRegularFileContents()
}
```

## When to use it

Use these utilities when an app imports attachments, handles filename collisions or references files outside its sandbox. For bundled assets alone, Foundation may be sufficient. This is a resource layer, not a document store or media editor.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJFileResources`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
