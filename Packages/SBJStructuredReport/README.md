# SBJStructuredReport

Generate a PDF of the annotations, semantic methods and nomenclature of an annotated structure. Share the business vocabulary, definitions and rules across departments without maintaining a parallel glossary. The report describes declarations rather than live instance values.


Reports are release-review artifacts: inspect declared types and rules in a view or PDF before any instances exist, without maintaining a separate schema spreadsheet.

## Example

```swift
import SBJStructure
import SBJStructuredReport

let catalog = SBJDefinitionCatalog(MyModel.self)
let alphabetized = catalog.sorted(using: .init(
    typeSort: .alphabetical,
    propertySort: .alphabetical,
    caseSort: .declaration
))
```

## When to use it

Use declaration reports when reviewers need terminology and model definitions synchronized with the source. A hand-written glossary may suffice for a few fields. This reports declared structure, not live instance data or a printed character sheet.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJStructuredReport`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
