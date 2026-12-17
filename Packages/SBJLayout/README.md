# SBJLayout

Describe newspaper/print-style layouts as composable renderables rather than manually positioning every drawing command. Measure content before drawing, use grids and tracks for layout, and declare legal page breaks before generating a PDF. Unlike SwiftUI, this is a bounded drawing and pagination engine.


The renderable system also includes named AcroForm text fields, checkboxes and radio groups for fillable PDFs, separate from on-screen editing.

## Example

```swift
let grid = Grid(
    cols: .init([
        Track(.fixed(90), align: .right),
        Track(.fill(), align: .left),
    ]),
    rows: .init(gap: 6)
) {
    JCSText(verbatim: "Name")
    JCSText(verbatim: "Ada Lovelace")
}
```

## When to use it

Use this for variable-length printable documents, tables and legal page breaks. For a fixed one-page output, a direct PDF template may suffice; this library is not a replacement for general SwiftUI screen layout.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJLayout`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [PaginationRules.md](Documentation/PaginationRules.md) — Normative directive-based pagination rules.
- [PdfHosting.md](Documentation/PdfHosting.md) — SwiftUI/PDFKit hosting and PDF presentation responsibilities.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
