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

## Property overlays

`SBJStructuralPropertyOverlay` refines atomicity with an explicit projected value.
`SBJStructuralType.isAtomic` recognizes overlay conformance directly; the overlay
protocol does not inherit the macro-associated atomic marker.
Its static `SBJPropertyOverlay<Self>` associates existing structural key paths;
no synthetic Swift property or storage is needed. The containing occurrence
supplies the semantic name. The canonical structural definition is unchanged.

The live recipe sample `SBJStructureSampleLiveCooking` owns an oven temperature
object. Its overlay reads `observedTemperature: Double?` and writes
`targetTemperature: Double`. Missing feedback is `.unavailable`, not a null
write operand. Use `init(value:write:)` for an always-available read path.
Omitting the write path declares a read-only overlay. Both paths must refer to
existing structural metadata; a missing or non-writable declaration fails closed.
The write metadata supplies constraints and presentation hints. `precheck` on
the descriptor checks value constraints only; the prospective transaction also
checks the actual owner's business invariant before assignment.

For a live owner conforming to `SBJProspectiveInvariantCheckable`, use
`propertyOverlay.transaction(owner:valueType:revision:authorize:)` to bind the
existing prospective transaction to the write key path. The transaction retains
its serialization, revision, review and cancellation requirements. Assignment
is not evidence of feedback or physical delivery. No rollback is promised.

The sample use cases cover unavailable feedback, independent read/write values,
constraint and owner rejection before assignment, automatic and reviewed
assignment, read-only overlays and incorrect operand type. Existing constituent
metadata remains available. The live cooking sample is separate from the
serializable recipe fixture to avoid changing its document schema.

This layer does not automatically substitute overlays in canonical traversal,
summary, Editor or Semantics. Consumers explicitly select the overlay contract;
those integrations are subsequent work. Method-backed access and detached
value-type overlay assignment are not implemented by this live transaction API.
