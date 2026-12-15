# Architecture

The catalog registers root types and follows declared nested types using SBJStructure metadata without model instances. Catalog options control sorting separately from traversal. PDF generation converts the catalog to SBJLayout renderables; the SwiftUI viewer owns settings and presentation, using the common sharing vocabulary. The report is a consumer of business semantics, not a second source of definitions.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md), [SBJLayout](../../SBJLayout/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.

Report headings use SBJStructure's resolved primary names. Swift declarations are shown separately using canonical identifiers, type names and constructor labels; a title never replaces a Swift declaration. A property or case title is its resolved primary name, not an optional indicator that a title was explicitly supplied. Original declared nomenclature remains available through `info`.

## Structural transactions

Reports communicate declared definitions and supported constraints. They do not grant authorization or establish that a proposed mutation committed. Revision-bound transaction coordination and verified outcomes belong to [SBJStructure](../../SBJStructure/Documentation/StructuralTransactions.md); authorization policy and persistence remain application-owned.
