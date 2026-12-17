# SBJStructuredSemantics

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
- [DesignPrinciples.md](Documentation/DesignPrinciples.md) — Normative design constraints and ownership decisions. Read before changes affecting this subject.
- [Testing.md](Documentation/Testing.md) — Verification scope, regression coverage and limitations. Read before changes affecting this subject.
- [FutureArchitecture.md](Documentation/FutureArchitecture.md) — Proposed direction and boundaries; not implemented guarantees. Read before changes affecting this subject.
- [Ownership.md](Documentation/Ownership.md) — Semantic ownership, cardinality and human operations. Read before changes affecting this subject.
- [SemanticPaths.md](Documentation/SemanticPaths.md) — Path resolution, exact addressing and ambiguity. Read before changes affecting this subject.
- [SemanticStructure.md](Documentation/SemanticStructure.md) — Semantic catalog and structural discovery. Read before changes affecting this subject.
- [SemanticTransactions.md](Documentation/SemanticTransactions.md) — Semantic transaction integration and address continuity. Read before changes affecting this subject.
- [StructuralMethods.md](Documentation/StructuralMethods.md) — Declared methods, discovery and invocation/navigation contracts. Read before changes affecting this subject.
- [Values.md](Documentation/Values.md) — Typed semantic values and operations. Read before changes affecting this subject.
- [Vocabulary.md](Documentation/Vocabulary.md) — Static vocabulary and terminology projection. Read before changes affecting this subject.

Keep the root README documentation links, domain problem and applicable feature guides synchronized with supported behavior. Update umbrella documents only when the corresponding cross-package contract changes. Distinguish supported behavior, proposed architecture and verification evidence.

## Package-specific guidance

Follow the [repository-wide instructions](../../AGENTS.md). This package applies human concepts to SBJStructure using SBJLocalization nomenclature. Depend only on the foundational structural and nomenclature contracts. Keep operations deterministic and independent of the caller's interaction and execution policy. Restrict lexical normalization to literal comparisons, case folding and, when explicitly appropriate, trimming; do not tokenize prose, infer intent, correct spelling, singularize, or substitute synonyms. Preserve canonical literal keys on execution paths. Use SBJStructure's canonical recipe and shared edge samples. Preserve actual ownership, duplicate names, and completeness separately from exact address validity. Do not treat semantic discovery as permission to mutate or commit. Keep algorithms and their supported semantics documented; do not conflate proposed ownership operations with available operations.

Use SBJStructure for revision-bound transaction coordination when live document operations require it. Do not duplicate its candidate staging, approval enforcement or commit verification. Keep semantic target and member continuity independent of document revision continuity.

Extend the existing structural coordinator for exact semantic assignments rather than introduce a second transaction coordinator. Require the document revision at which an address was selected; resolve literal keys on detached state and preserve structural outcomes and errors. Do not reuse cached mutation locations or silently reselect a target after a revision change.

Own operational and projection semantics, not the language or interaction used to convey them. Consolidate terminology through the shared projection contract; preserve distinct selected meanings, literal identities, ownership when required and completeness. Keep consumer-specific adapters, communication representations, selection policies and resource accounting outside this package.
