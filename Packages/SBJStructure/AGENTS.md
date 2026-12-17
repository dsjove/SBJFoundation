# SBJStructure agent instructions

## Required reading and documentation discovery

All links are relative to this package root. Open the linked files directly from the checkout; do not assume arbitrary Markdown files are automatically loaded.

### Foundation-wide requirements

- [SBJFoundation AGENTS.md](../../AGENTS.md) — mandatory repository-wide instructions; read before working in this package. Local guidance supplements these rules.
- [CodingStandards.md](../../Documentation/CodingStandards.md) — mandatory formatting, coding style, API design, ownership, compatibility, testing and verification standards; read before source or test changes.
- [SemanticHierarchy.md](../../Documentation/SemanticHierarchy.md) — conceptual architecture and semantic-stack responsibility boundaries; read before changes affecting cross-package behavior or ownership.
- [PackageDependencies.md](../../Documentation/PackageDependencies.md) — actual package dependency graph; read before changing dependencies.
- [DomainProblem.md](../../Documentation/DomainProblem.md) — umbrella purpose and package selection; read when changing package scope.
- [DomainExample.md](../../Documentation/DomainExample.md) — shared illustrative domain and acceptance scenarios; read for domain examples, not as a replacement for canonical test fixtures.
- [Testing.md](../../Documentation/Testing.md) — umbrella test strategy and shared test plan; consult when planning verification.

### Package documentation

Read the [package README](README.md) for the public overview. Read the relevant owning documents below before changing the corresponding contracts, behavior, architecture or tests.

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain. Read before changes affecting this subject.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions. Read before changes affecting this subject.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns. Read before changes affecting this subject.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures. Read before changes affecting this subject.
- [AnnotationsAndValues.md](Documentation/AnnotationsAndValues.md) — Structural data annotations and reusable values. Read before changes affecting this subject.
- [CollectionAnnotations.md](Documentation/CollectionAnnotations.md) — Collection declaration metadata and member behavior. Read before changes affecting this subject.
- [Configuration.md](Documentation/Configuration.md) — Structural configuration and customization. Read before changes affecting this subject.
- [StructuralIsolation.md](Documentation/StructuralIsolation.md) — Isolation of structured values and resulting changes. Read before changes affecting this subject.
- [StructuralMethods.md](Documentation/StructuralMethods.md) — Declared methods, discovery and invocation/navigation contracts. Read before changes affecting this subject.
- [StructuralModelGuide.md](Documentation/StructuralModelGuide.md) — Declaring and using structured models. Read before changes affecting this subject.
- [StructuralTransactions.md](Documentation/StructuralTransactions.md) — Structural document identity, revision, candidate review and commit. Read before changes affecting this subject.
- [StructureMetadataContracts.md](Documentation/StructureMetadataContracts.md) — Metadata declaration and access contracts. Read before changes affecting this subject.
- [SwiftSourceEncoding.md](Documentation/SwiftSourceEncoding.md) — Structural Swift source encoding design and constraints. Read before changes affecting this subject.
- [Units.md](Documentation/Units.md) — Unit-aware values and conversions. Read before changes affecting this subject.
- [ValueOperations.md](Documentation/ValueOperations.md) — Typed value operations and supported behavior. Read before changes affecting this subject.

Keep the root README documentation links, domain problem and applicable feature guides synchronized with supported behavior. Update umbrella documents only when the corresponding cross-package contract changes. Distinguish supported behavior, proposed architecture and verification evidence.
