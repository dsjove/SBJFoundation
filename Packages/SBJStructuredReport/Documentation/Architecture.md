# Architecture

The catalog registers root types and follows declared nested types using SBJStructure metadata without model instances. Catalog options control sorting separately from traversal. PDF generation converts the catalog to SBJLayout renderables; the SwiftUI viewer owns settings and presentation, using the common sharing vocabulary. The report is a consumer of business semantics, not a second source of definitions.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md), [SBJLayout](../../SBJLayout/README.md)

See [Public interfaces](PublicInterfaces.md) for usage.

Report headings use SBJStructure's resolved primary names. Swift declarations are shown separately using canonical identifiers, type names and constructor labels; a title never replaces a Swift declaration. A property or case title is its resolved primary name, not an optional indicator that a title was explicitly supplied. Original declared nomenclature remains available through `info`.

## Structural transactions

Reports communicate declared definitions and supported constraints. Each definition property retains Structure's local `SBJPropertyAssignment` alongside declared access; it does not compute effective permissions for a particular object graph. An immutable reference slot and a writable property of its referenced type are different declarations. They do not grant authorization or establish that a proposed mutation committed. Revision-bound transaction coordination and verified outcomes belong to [SBJStructure](../../SBJStructure/Documentation/StructuralTransactions.md); authorization policy and persistence remain application-owned.

## Review as a release activity

The definition catalog provides a common artifact for people who do not read Swift. Keep resolved labels alongside canonical Swift identifiers so that a reviewer can discuss the field while an engineer can locate the declaration. Generate from the version under review, choose traversal independently of sorting, and do not include instance data by treating a schema report as an export. A reviewer may find an optional defense rating without the expected readiness rule; that is a useful review finding, not evidence that the report should invent a rule. Use executable tests for enforcement and keep private state outside the discoverable catalog.

Reporting uses property and enum-case nomenclature summaries, details and symbols while omitting accessibility overrides. Reporting visibility and formatting remain separate from nomenclature.

## Semantic atomicity metadata

Type atomicity is a default; each property exposes its override, effective atomicity and optional member override. The PDF reports these declarations and includes them in specialization grouping. Canonical definitions remain discoverable regardless of atomicity. The catalog and PDF report the independent direct-value and declared-child capabilities and projected value type from Structure, under the catalog traversal options. Overlay read and write sources remain separate from the owning declaration. No instance summary is evaluated by the definition report.
