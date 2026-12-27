# Design principles

## Human meaning is independent of storage

Nomenclature and semantic type describe information in its domain. A contextual property title specializes the owned type's meaning; it need not repeat its definition. Ownership cardinality, supported references and permitted operations should communicate the relationship without requiring knowledge of implementation types. Declared information and current occurrences are distinct and must not be substituted for one another.

## Explicit inputs and deterministic interpretation

Supply structured keys, values, source and limits explicitly. Only basic lexical comparison is appropriate: literal matching, case folding and explicitly applicable trimming. Do not infer intent, repair spelling, parse possessives, tokenize sentences or generate synonyms. Declared aliases are available vocabulary, not implicit execution addresses. An exact address retains literal canonical keys, including whitespace and numeric names.

## Resolution is not execution

Resolution can explore partially specified and reordered keys. Rank coverage before relative order and endpoint match. Missing intermediate ownership levels, absolute depth and collection expansion do not constitute inferior matches. A score describes structural correspondence, not the likelihood of intended meaning. Group equivalent alternatives without inventing combinations across owners. Prefer the full-coverage result tier when it exists; partial matches are fallback evidence. Preserve duplicates, uncertainty and truncation. Exact navigation validates a concrete address against its supplied source and never selects an arbitrary ambiguous member.

## Bounded, adaptable structural work

The caller supplies traversal order and bounds, projection bounds, vocabulary disclosure options and source. Exhaustion and omission are explicit rather than hidden. SBJStructure exclusively owns traversal scheduling and node budgets; the semantic catalog and resolver consume its walker. Matching and traversal remain deterministic under the same inputs and options. Ownership-first and sibling-first control exploration and tie order, not weight. Intentional selection of the full-match tier is distinct from incomplete exploration or truncation within that tier. See [Semantic paths](SemanticPaths.md); additional programmer-defined structural priorities and ownership reference strategies remain design work.

## Reuse established structure

Use generated metadata and typed access, existing construction policies, validation and isolation. Do not reconstruct structural metadata by inventing a parallel domain model. Semantic access establishes what the structure supports. For revision-bound assignment, resolve the exact address inside the detached candidate and use the structural coordinator for permission enforcement, revision checks, candidate-bound review and commit verification. For a live prospective assignment, use the same exact semantic address, projected type and Structure precheck before the designated setter. Semantic projection does not choose the consumer transaction mode. Application policy and persistence remain host responsibilities. Preserve data representations and initializer behavior until their compatibility requirements and architectural ownership are established.

## Operational and projection semantics

Operational semantics defines what a human-oriented operation means, which targets and operands it accepts, which capabilities are available and what consequences it has. It does not define prose, interaction controls or communication contracts.

Projection semantics defines a purposeful view of semantic information and the information retained, omitted, grouped or consolidated by that view. A flat terminology projection can consolidate the same literal primary name across ownership locations; an ownership projection must retain those distinct locations. Consolidation is relative to the selected attributes, not inferred business equivalence. Distinct selected definitions remain distinct, and an incomplete definition must not silently bridge conflicting definitions.

Keep projections independent of the caller. Expose structured semantic results rather than an adapter-specific representation. Selection of a projection for a particular consumer, communication formatting, interaction sequencing and consumer-specific resource accounting remain outside this package. Do not introduce abstractions merely to anticipate other consumers.
