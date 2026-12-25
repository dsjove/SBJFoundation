# SBJStructuredSemantics

Apply human concepts to structured information through operational and projection semantics. Interpret declared meaning, contextual names, ownership and current values using SBJStructure and SBJLocalization. Expose typed operations and consumer-independent projections rather than communication adapters.

The library operates on explicit structured inputs. It performs deterministic lexical key matching and bounded structural traversal, not natural-language interpretation.

Build and test with Swift 6.4 and the sibling packages.


Declaration discovery, contextual candidate resolution and exact typed paths let non-UI consumers work with ownership rather than hard-coded storage paths. Bounded evidence and ambiguity are explicit; live mutation remains subject to structural and host contracts.

## When to use it

Use this when multiple consumers must discover and address domain values by declared meaning and contextual keys, rather than hard-coded Swift storage paths. A few explicit functions may suffice for a small command set. Resolution is deterministic, not language interpretation or authorization.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJStructuredSemantics`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [DesignPrinciples.md](Documentation/DesignPrinciples.md) — Normative design constraints and ownership decisions.
- [Testing.md](Documentation/Testing.md) — Verification scope, regression coverage and limitations.
- [FutureArchitecture.md](Documentation/FutureArchitecture.md) — Proposed direction and boundaries; not implemented guarantees.
- [Ownership.md](Documentation/Ownership.md) — Semantic ownership, cardinality and human operations.
- [SemanticPaths.md](Documentation/SemanticPaths.md) — Path resolution, exact addressing and ambiguity.
- [SemanticProjection.md](Documentation/SemanticProjection.md) — Consumer-independent projection, atomicity and property overlays.
- [SemanticStructure.md](Documentation/SemanticStructure.md) — Semantic catalog and structural discovery.
- [SemanticTransactions.md](Documentation/SemanticTransactions.md) — Semantic transaction integration and address continuity.
- [StructuralMethods.md](Documentation/StructuralMethods.md) — Declared methods, discovery and invocation/navigation contracts.
- [Values.md](Documentation/Values.md) — Typed semantic values and operations.
- [Vocabulary.md](Documentation/Vocabulary.md) — Static vocabulary and terminology projection.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
