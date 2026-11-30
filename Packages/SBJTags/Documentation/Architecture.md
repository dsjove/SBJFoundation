# Architecture

The model protocols define tags, owners, assignments and primary designation independently of UI. Ordered filters evaluate assignment criteria. Tag bags abstract available tags; the SwiftData implementation uses a caller-provided model context and factory. Codable values carry portable identity/name/color without relationships. SwiftUI views edit assignments/definitions/filters, and SBJLayout adapters render tag chips. Host owns persistence and synchronization policy.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJDocuments](../../SBJDocuments/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md), [SBJFileResources](../../SBJFileResources/README.md), [SBJHelp](../../SBJHelp/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJLayout](../../SBJLayout/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
