# Semantic matching and retrieval

The normative [Design principles](DesignPrinciples.md) govern this subsystem. Structural discovery is available independently of semantic retrieval.

## Structural information and responsibility

`SBJSemanticReadSnapshot.semanticIndex` projects authoritative declarations, paths, wildcard positions, names, aliases, source identifiers, ancestry, descriptions and kind. The static index contains no live values. The guided index additionally exposes eligible structural methods. `SBJAIRuntimeMemberIndex` deterministically enumerates snapshot-bound member identities, keys, titles and collection paths; it does not match human expressions. Exact structured address realization and historical reference revalidation remain independent of retrieval.

## Optional AI service

`SBJAINoSemanticMatching()` is the default on all platforms and returns no candidates. Structural discovery and explicit address resolution remain available. To enable semantic retrieval, supply a trained service:

```swift
let reasoning = SBJAIConfiguration.Reasoning(
    strategy: .guided,
    semanticMatching: SBJAIEmbeddingSemanticMatching.standard
)
```

The standard embedding strategy is an explicit opt-in to Apple's English sentence embedding on supported Apple silicon platforms. Otherwise it supplies no semantic service. Custom `SBJAIEmbeddingProvider` instances can be injected through `SBJAIEmbeddingSemanticMatching(embedding:name:)`; alternatively implement `SBJAISemanticMatchingStrategy` with an actual semantic service. The opaque original query and structural entry representations go to that service. Comparable scores are returned in entry order; ordinary score ranking, validity checks and stable tie-breaking are deterministic. The legacy `lexical` score field remains in public/wire types for compatibility; the built-in strategies return zero. Missing vectors produce no score. Failure does not invoke another linguistic implementation.

The optional strategy receives static templates and bounded concrete address realizations. The runtime scan is limited to 4,096 collection queries and 8,192 identities; concrete realization is capped at 4,096 addresses. The order and cap are structural/resource policy, not language relevance. Results are partial; a missed candidate does not prove absence. Concrete keys and titles occupy the same metadata positions as static nomenclature. A model can select any visible valid row or request further discovery. Automatic hints can be disabled independently with `automaticRetrievalHints: false`.

## Model-facing operations

- Native `findPaths(query:)` and guided `searchStructure` are optional AI-service retrieval operations. No service yields no candidates; service failure leaves structural discovery available. Native results retain the same compact JSON candidate shape and are bounded to five candidates, 4,096 UTF-8 bytes and the measured per-tool budget.
- `discoverStructure` / `inspectStructure` expose declaration children with explicit paths and continuation. `findMembers` accepts a literal identifier/title substring filter or empty input for enumeration. Guided `discoverMembers` enumerates actual keys and titles. `readKeys` and metadata operations remain available. No filter accepts a free-form sentence for semantic interpretation.
- Select concrete rows or wildcard templates with explicit member selectors. Exact keys win; duplicate titles remain ambiguous. Resolve against the actual parent and current document revision. Preserve nested collection positions and positional-reference rules. Historic addresses are revalidated independently of the human's wording, and unavailable references cannot silently substitute a different member.

The model selects the intended target, even if it has a lower rank or was not retrieved. Scores are navigation hints, not intent, authority, current values or certainty. The actor validates and executes structured decisions.
