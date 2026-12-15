# SBJFoundation

SBJFoundation is an umbrella Swift package for Apple-platform applications. Add it when an application uses several SBJ libraries and you want a single package dependency and a coordinated set of local library versions. Import the individual modules that supply the functionality you use; the umbrella has no public API of its own. For smaller projects, choose the individual packages instead.

## Architecture

- [Package dependencies](Documentation/PackageDependencies.md) — the direct package dependency graph.
- [Semantic hierarchy](Documentation/SemanticHierarchy.md) — the responsibilities and problems solved by each layer, illustrated with Chair.
- [Testing](Documentation/Testing.md) — independent package testing and the shared workspace plan.

## Packages

- [SBJLocalization](Packages/SBJLocalization/README.md) — Single source of truth for business vocabulary, semantic symbols, presentation text, accessibility and business rules.
- [SBJCamera](Packages/SBJCamera/README.md) — Cross-platform camera capture and native camera adapters.
- [SBJLocation](Packages/SBJLocation/README.md) — Observable location acquisition and Codable location measurements.
- [SBJFileResources](Packages/SBJFileResources/README.md) — File content, resource references, scoped access, attachments and preferences.
- [SBJStructure](Packages/SBJStructure/README.md) — Compile-time annotations, automatic property discovery, structural operations and reusable Codable values.
- [SBJStructuredSemantics](Packages/SBJStructuredSemantics/README.md) — Human meaning, ownership, references, deterministic resolution and semantic operations.
- [SBJStructuredAI](Packages/SBJStructuredAI/README.md) — Prototype natural-language interaction with annotated structures.
- [SBJDocuments](Packages/SBJDocuments/README.md) — App-owned package document storage and SwiftData/Core Data lifecycle utilities.
- [SBJHelp](Packages/SBJHelp/README.md) — Uniform in-app help with application information and semantic content injection.
- [SBJUIVocabulary](Packages/SBJUIVocabulary/README.md) — Reusable SwiftUI controls, presentation conventions and platform adapters.
- [SBJLayout](Packages/SBJLayout/README.md) — Measure-first print layout, pagination and PDF presentation.
- [SBJStructuredReport](Packages/SBJStructuredReport/README.md) — Type-level reports of business vocabulary, definitions and annotations.
- [SBJTags](Packages/SBJTags/README.md) — Tag assignment, filtering, SwiftData, Codable, SwiftUI and printable tags.
- [SBJStructuredEditor](Packages/SBJStructuredEditor/README.md) — Automatically generated SwiftUI editors for annotated structures.
- [SBJImaging](Packages/SBJImaging/README.md) — Image and movie resources, viewing, editing and media workflows.
