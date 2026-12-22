# SBJFoundation

SBJFoundation is an umbrella Swift package for Apple-platform applications. Add it when an application uses several SBJ libraries and you want a single package dependency and a coordinated set of local library versions. Import the individual modules that supply the functionality you use; the umbrella has no public API of its own. For smaller projects, choose the individual packages instead.

## What problems does it solve?

The libraries address recurring Apple-platform application needs: shared business terminology and structural discovery; generated editors and declaration reports; semantic navigation and natural-language integration; storage, media, help, tags, layout, reusable UI and device communication. The semantic stack lets multiple consumers share model definitions rather than each reimplementing discovery and terminology. Supporting packages can be used independently where they solve a demonstrated need.

For example, a role-playing character sheet can start with ordinary Swift models and a custom form. When a tester needs a generated editor, a reviewer needs a declaration report and a player needs natural-language access, shared model metadata and typed operations may reduce duplicated knowledge. Each layer should earn its place; a small app need not adopt the stack. AI acceptance limitations and supported operations are described in the owning package.

## Integration and verification

Add SBJFoundation as a package dependency when a coordinated set of libraries is useful. Import the individual library modules, not a new umbrella API. The [manifest](Package.swift) declares Swift tools 6.4 and minimum Apple-platform versions; individual packages may have additional requirements. Use the package links below to choose the appropriate libraries. The shared testing workspace and test plan coordinate independent package suites; see the testing guide for scope.

## Packages

- [SBJLocalization](Packages/SBJLocalization/README.md) — Single source of truth for business vocabulary, semantic symbols, presentation text, accessibility and business rules.
- [IoTByJove](Packages/IoTByJove/README.md) — Use IoTByJove for transport and discovery, IoTVendors for device protocols, or IoTFacilities for equipment, structural reports and reusable views.
- [SBJCamera](Packages/SBJCamera/README.md) — Cross-platform camera capture and native camera adapters.
- [SBJLocation](Packages/SBJLocation/README.md) — Observable location acquisition and Codable location measurements.
- [SBJFileResources](Packages/SBJFileResources/README.md) — File content, resource references, scoped access, attachments and preferences.
- [SBJStructure](Packages/SBJStructure/README.md) — Compile-time annotations, automatic property discovery, structural operations and reusable Codable values.
- [SBJStructuredSemantics](Packages/SBJStructuredSemantics/README.md) — Human meaning, ownership, references, deterministic resolution and semantic operations.
- [SBJStructuredAI](Packages/SBJStructuredAI/README.md) — Prototype natural-language interaction with annotated structures.
- [SBJDocuments](Packages/SBJDocuments/README.md) — App-owned package document storage and SwiftData/Core Data lifecycle utilities.
- [SBJHelp](Packages/SBJHelp/README.md) — Uniform in-app help with application information and semantic content injection.
- [SBJUIVocabulary](Packages/SBJUIVocabulary/README.md) — Reusable SwiftUI controls, presentation conventions and platform adapters.
- [SBJGauge](Packages/SBJGauge/README.md) — SwiftUI radial displays and continuous value controls.
- [SBJLayout](Packages/SBJLayout/README.md) — Measure-first print layout, pagination and PDF presentation.
- [SBJStructuredReport](Packages/SBJStructuredReport/README.md) — Type-level reports of business vocabulary, definitions and annotations.
- [SBJTags](Packages/SBJTags/README.md) — Tag assignment, filtering, SwiftData, Codable, SwiftUI and printable tags.
- [SBJStructuredEditor](Packages/SBJStructuredEditor/README.md) — Automatically generated SwiftUI editors for annotated structures.
- [SBJImaging](Packages/SBJImaging/README.md) — Image and movie resources, viewing, editing and media workflows.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [DomainExample.md](Documentation/DomainExample.md) — Canonical illustrative character-sheet domain, rules and acceptance scenarios.
- [CodingStandards.md](Documentation/CodingStandards.md) — Normative shared coding, API, testing and verification standards.
- [The Story of Semantic Architecture](Documentation/The%20Story%20of%20Semantic%20Architecture.md) — Problem-first narrative and conceptual responsibilities of the semantic stack.
- [PackageDependencies.md](Documentation/PackageDependencies.md) — Actual local manifest dependency graph.
- [Testing.md](Documentation/Testing.md) — Verification scope, regression coverage and limitations.

For contributors: [repository agent instructions](AGENTS.md).
