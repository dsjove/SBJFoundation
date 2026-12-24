# Structural foundation for semantic projection

## Invariants

Structural composition, semantic atomicity, presentation and search are independent concerns. Structural traversal, comparison, validation and transactions must not lose constituents merely because an occurrence is atomic. Semantic possession traversal stops at effective atomic boundaries. Property overrides apply to occurrences; optional types inherit their wrapped type's default; collections default to nonatomic. Atomicity does not imply mutability, addressability or transactional indivisibility.

`SBJAtomicStructuralValue` declares default semantic atomicity. Scalar classification remains a compatibility default for existing `SBJStructuralScalar` conformers. `SBJStructuralSearchAtomic` is a search capability, not a semantic declaration. Foundation search leaves explicitly declare both capabilities. Built-in unit enums explicitly conform to `SBJAtomicStructuralValue`, independently of measurement composition. `UnitType` does not require semantic atomicity; application-defined units may opt in using the marker or the structure macro. Application types that previously relied solely on search conformance for semantic atomicity must explicitly adopt the semantic marker if intended.

`SBJStructuralSummary` provides deterministic presentation, independent of atomicity. Domain summaries take precedence over generic fallbacks. A summary is neither an authoritative typed value nor a complete list of possessions. It may depend on presentation locale. Structural representation remains available independently.

## Boundaries for subsequent layers

Semantic projection should combine authoritative occurrence identity, nomenclature, meaning, effective atomicity, summary, state, value, possessions and capabilities as requested. Projection extent and requested information are independent of atomicity. Semantic addressing belongs to the semantic navigation layer; this package does not invent executable semantic addresses. No AI-specific classifications belong here.

## Correctness and evaluation

Structural and semantic contracts are deterministic for fixed inputs, configuration and snapshot. AI interpretation, tool selection, clarification, termination and generated explanations are probabilistic. Individual native inference failures do not establish a structural defect. Evaluate model behavior across repeated scenarios, separately from deterministic contract tests. Invalid requests, authorization, validation, transaction integrity and resource bounds remain enforced independently of inference. Do not modify structural semantics solely to improve an individual model trajectory.

## Scope of this revision

Separate search classification from semantic atomicity, explicitly classify units and Foundation leaves, and honor the atomic root boundary for direct associated-enum traversal. Preserve scalar compatibility, summary behavior, structural traversal and transactions. Semantic projection, semantic address construction and AI evaluation changes are deferred to their owning layers.
