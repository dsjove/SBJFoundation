# Architecture

The catalog registers root types and follows declared nested types using SBJStructure metadata without model instances. Catalog options control sorting separately from traversal. PDF generation converts the catalog to SBJLayout renderables; the SwiftUI viewer owns settings and presentation, using the common sharing vocabulary. The report is a consumer of business semantics, not a second source of definitions.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md), [SBJLayout](../../SBJLayout/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
