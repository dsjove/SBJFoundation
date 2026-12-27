# Semantic paths

`SBJResolvedKeyPath` is an ordered exact path relative to the connected root; `[]` denotes the root. `SBJPathNavigation` validates each component, supports static or supplied snapshot navigation, and describes immediate children and nomenclature. Exact navigation never substitutes approximate names. Ambiguous names and incomplete evidence are explicit failures. Optional layers may be transparent; an enumeration payload retains the case key. Runtime collection ownership is preserved.

`SBJPathResolution` matches literal keys case-insensitively. One optional leading root primary name is removed before ranking; the prefix comparison ignores case and surrounding whitespace. A root-only request resolves to the empty path. Later occurrences of the same name remain ordinary keys, and the virtual root never contributes to the score. Exact navigation stays root-relative and does not strip a prefix. Other keys retain their literal whitespace. Coverage ranks first, then a normalized score comprising coverage (70%), relative order (20%), endpoint matching (10%). Order is omitted and weights normalized when fewer than two occurrences match. Depth, missing intermediate levels and collection expansion do not reduce rank. Matching does not perform spelling correction, synonym expansion or linguistic inference.

## Traversal order

The caller may select Structure’s `SBJTraversalOrder` when constructing a resolver. SBJStructure owns the shared bounded traversal machinery; Semantics supplies semantic child references and matching. See the [structural traversal ownership contract](../../SBJStructure/Documentation/Architecture.md#traversal-ownership). Ownership-first (the default) explores one owner's descendants before moving to the next sibling. Sibling-first explores all nodes at one semantic depth before their descendants. Siblings are visited in the established literal-key order in both modes. The walker bounds pending work by the remaining node budget, and a child's runtime value is not materialized simply because it was scheduled.

The declaration catalog also uses the Structure walker, in canonical ownership-first order. It retains declaration depth and per-ancestor cycle checks as source policy, not an independent traversal algorithm. Following a fixed exact address, enumerating immediate semantic children and projecting grouped paths remain semantic operations, not alternate graph search schedulers.

Traversal order determines exploration under resource limits and the order of equally ranked candidates. It does not change lexical correspondence, coverage, weight, addressability or exact navigation. Neither mode silently selects a target or removes a genuine full match merely because another match is shallower.

```swift
let resolver = SBJPathResolution(
	navigation: navigation,
	limits: .standard,
	traversalOrder: .siblingFirst
)
let result = try resolver.resolve(keys)
```

## Coverage and disclosure

A full match means every supplied key occurrence (after optional leading root orientation) has a distinct corresponding occurrence in the candidate path. Intermediate owners and reordered keys are permitted; neither path length nor weight determines full coverage. A full match need not be addressable. The resolver still finds contextual endpoints and useful partial collection-member hints, not every unrelated descendant of a matched ancestor.

If any full matches are observed, return only the ranked full matches. Otherwise return the ranked partial matches. Select this tier before applying the candidate limit. Missing lower-tier partial candidates are deliberately omitted, not evidence of an incomplete search. All full-match candidates remain eligible regardless of their relative weight or addressability.

`SBJResolutionComponent` groups concrete paths using literal keys, alternatives and dependent branch maps. Each branch consumes its own key and subpath before the common suffix. `containsResolvedPath` checks membership without generating Cartesian products. A grouped candidate is evidence, never an executable address.

Search completeness means traversal and disclosure of the selected match tier were exhaustive: incomplete traversal, discarded selected-tier candidates due to limits, or failure to project a selected candidate make `searchComplete` false. An omitted lower tier does not. Candidate expansion completeness remains separate; truncating an alternative list may leave an addressable observed subset. The aggregate `complete` requires both search and expansion completeness. Unrecognized keys are provisional unless evidence is complete. Resource limits never establish that an observed match is unique across unsearched or undisclosed candidates.

Semantic type is disclosed in descriptions, not an alternate execution key or automatic scoring bonus. Typed ordinal navigation does not change the current scoring algorithm.

Exact navigation establishes addressability against the supplied snapshot only. Consumers must revalidate freshness, identity and authority before operations.

## Typed positional paths

`SBJResolvedKeyPath(components:)` accepts `.key(String)` and `.ordinal(Int)` at each level. Ordinals are one-based and select array members in the supplied snapshot; they never imply a numeric literal title. A later component can select a property or another array member. Incomplete collection evidence, out-of-range ordinals, and non-array ordinal selection are rejected. Description and value navigation share the same exact contract. `init(keys:)` remains source-compatible. `literalKeys` returns nil for a mixed path; `keys` is a legacy display projection for mixed paths, never a lossless execution encoding. Use `components` to compose or transport mixed paths. Grouped resolution evidence still describes literal keys only; `containsResolvedPath` deliberately rejects mixed paths. Optional-wrapped collection ordinal navigation is not added here.

## Context is part of the evidence

A request represented by the keys Mira, Belt Pouch and Healing Potion may omit the Inventory property and arrive in a different key order. Resolution must retain each candidate's ownership context and expose bounds/incompleteness rather than assemble a target from independently matching words. Two identically named items remain two candidates until the consumer has enough information to select an exact address. A declaration search in an empty campaign can succeed even though no matching current occurrence exists. The matcher does not understand sentences, infer synonyms or correct spelling; normalization and scoring must follow its documented contract. An exact typed ordinal and an approximate literal key also have different roles. Do not hide incomplete results or treat candidate ranking as write authorization.

### Optional method description

Exact description can additionally select declared method metadata using the caller's method predicate. It exposes a literal overload signature and ordered parameter declarations without invoking the method or materializing the selected terminal solely for method discovery. Ambiguous signatures are omitted. Ordinary describe retains its property-only evidence; the consuming effect boundary must authorize and revalidate any invocation separately.
