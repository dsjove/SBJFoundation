# SBJLocalization

Define business meaning once, rather than repeating property names, explanations, icons, accessibility wording and rules in every view, help page or report. Nomenclature describes declarations; runtime presentation describes values; invariants express business rules. Context-aware layered lookup is a planned capability, not an implemented resolver.


The same declaration can serve visible labels, accessibility, contextual help, reports and AI discovery without making those expressions identical. Keep semantic identity separate from audience-specific wording; future locale/vendor/document resolution extends that design rather than replacing it.

## Example

```swift
import SBJLocalization

let info = SBJNomenclature(
    title: "Attunement",
    summary: "Current attunement state"
)
let accessibility = info.accessibility
// label: "Attunement"; hint: "Current attunement state"
```

`SBJNomenclature.children` groups related semantic definitions under stable keys,
for example the argument descriptions of a domain operation. Children can nest
recursively and participate in default resolution. See [Hierarchical nomenclature](Documentation/NomenclatureIntegration.md#hierarchical-nomenclature).

## When to use it

Use shared definitions when terminology, symbols and accessibility wording must agree across several consumers. For one screen, ordinary localized strings may suffice. Descriptive metadata does not enforce business rules or grant access.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJLocalization`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [FutureArchitecture.md](Documentation/FutureArchitecture.md) — Proposed direction and boundaries; not implemented guarantees.
- [DomainMeaning.md](Documentation/DomainMeaning.md) — Expressing domain meaning on ordinary Swift types.
- [NomenclatureIntegration.md](Documentation/NomenclatureIntegration.md) — Nomenclature, symbols, accessibility and help integration.
- [Utilities.md](Documentation/Utilities.md) — Shared dependency-free utilities.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
