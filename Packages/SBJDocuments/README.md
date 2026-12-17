# SBJDocuments

Centralize the boilerplate and platform idiosyncrasies of iCloud file packages and SwiftData/Core Data. Choose `PackageDocumentLibrary` for app-owned document packages and `CoreDataStorage` for model containers and lifecycle support. Your app retains ownership of its data model and business policies.


The persistence support also includes logical-root reconciliation for SwiftData: caller-defined idempotent merging preserves content before duplicate deletion, rather than assuming synchronization is already complete.

## Example

```swift
import SBJDocuments

// MyDocument conforms to PackageDocument.
let library = PackageDocumentLibrary<MyDocument>(builtInDocuments: [])
try await library.load()
let document = try await library.createDocument()

// After mutating the document's domain state:
library.documentDidChange(document)
try await library.save(document)
```

## When to use it

Use this when documents contain multiple files, built-in templates, or need common document and model-container lifecycle handling. A single Codable file may be sufficient for a small app. Schema, migration and business policy remain application responsibilities.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJDocuments`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [CoreDataStorage.md](Documentation/CoreDataStorage.md) — SwiftData/Core Data lifecycle and reusable persistence facilities.
- [DocumentStorage.md](Documentation/DocumentStorage.md) — App-owned file-package document storage and lifecycle.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
