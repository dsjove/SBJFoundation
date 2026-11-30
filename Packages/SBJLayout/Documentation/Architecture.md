# Architecture

The core is a measure/render contract, with geometry and tracks defining bounds and `Grid` composing child renderables. Drawing components turn content into measured/renderable primitives. Pagination transforms logical content and page chrome into page placements without redefining grid identity. PDF generation consumes the paginated renderables; PDF presentation owns viewing, navigation and search rather than document persistence. Platform drawing adapters isolate native APIs. Nomenclature and value types come from lower-level libraries.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJFileResources](../../SBJFileResources/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
