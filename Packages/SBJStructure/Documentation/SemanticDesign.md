# Structural foundation for semantic projection

## Invariants

Structural composition, semantic atomicity, projected value access, presentation and search are independent concerns. Structural traversal, comparison, validation and transactions must not lose constituents merely because an occurrence is atomic. Compact possession traversal stops at effective atomic boundaries; explicit component inspection uses structural traversal without the semantic-possession option. Atomicity alone does not prohibit a consumer from explicitly resolving or accessing a discoverable component. SBJStructuralStringScalar is the explicit exception for semantic projection: the domain value has a whole literal representation and no semantic children, while its underlying Structure metadata remains available to explicit structural inspection. Property overrides apply to occurrences; optional types inherit their wrapped type's default; collections default to nonatomic. Atomicity does not imply mutability, addressability or transactional indivisibility.

`SBJAtomicStructuralValue` declares default semantic atomicity. Scalar classification remains a compatibility default for existing `SBJStructuralScalar` conformers. String scalars have default atomicity independently of the macro-generated atomic marker. `SBJStructuralSearchAtomic` is a search capability, not a semantic declaration. Foundation search leaves explicitly declare both capabilities. Built-in unit enums explicitly conform to `SBJAtomicStructuralValue`, independently of measurement composition. `UnitType` does not require semantic atomicity; application-defined units may opt in using the marker or the structure macro. Application types that previously relied solely on search conformance for semantic atomicity must explicitly adopt the semantic marker if intended.

`SBJStructuralSummary` provides deterministic presentation, independent of atomicity. Domain summaries take precedence over generic fallbacks. A summary is neither an authoritative typed value nor a complete list of possessions. It may depend on presentation locale. Structural representation remains available independently.

## Value and child capabilities

`SBJStructuralType.valueCapabilities` derives independent direct value access,
effective atomicity, projected operand type, declared child capability and
overlay metadata from the same type and occurrence hints used by traversal.
Definition properties and runtime occurrences expose that query. Child capability
is conditioned on the selected traversal options, not on current collection
cardinality or optional presence. Optional wrappers are transparent for the
child capability: an optional scalar does not acquire a domain possession.
An opaque leaf has a logical value even when a particular consumer cannot encode
it. A non-atomic compound owner without an overlay has no direct domain value;
its full structural representation is still accessible. No getters are evaluated
to establish these facts. Consumers must distinguish absent feedback, empty
possessions, unrequested enumeration and truncated evidence.

## Boundaries for subsequent layers

Semantic projection should combine authoritative occurrence identity, nomenclature, meaning, effective atomicity, summary, state, value, possessions and capabilities as requested. Projection extent and requested information are independent of atomicity. Semantic addressing belongs to the semantic navigation layer; this package does not invent executable semantic addresses. No AI-specific classifications belong here.

## Correctness and evaluation

Structural and semantic contracts are deterministic for fixed inputs, configuration and snapshot. AI interpretation, tool selection, clarification, termination and generated explanations are probabilistic. Individual native inference failures do not establish a structural defect. Evaluate model behavior across repeated scenarios, separately from deterministic contract tests. Invalid requests, authorization, validation, transaction integrity and resource bounds remain enforced independently of inference. Do not modify structural semantics solely to improve an individual model trajectory.

## Property overlays

Atomicity and property overlays may both support a compact single-value
presentation, but express different contracts. Atomicity describes composition:
for example, a measurement's magnitude and unit collectively form its domain
value. An overlay describes access: designated properties supply the read and
write operands for a logical value whose type is independent of the owner's
type. The accessors may represent observation and requested control rather
than parts of one composite value.

`SBJStructuralPropertyOverlay` is independent of `SBJAtomicStructuralValue`.
An overlay alone never makes its owner atomic and does not truncate compact
possession traversal. Explicit atomic declarations and occurrence overrides
remain available and do not disable the overlay. Consumers may present the
overlay as one value by default and still support explicit component access.
Both contracts preserve the canonical discoverable properties and their
identity.

The static `SBJPropertyOverlay<Self>` descriptor associates existing structural
key paths; no synthetic Swift property or storage is needed. The containing
occurrence supplies the owner's semantic name. The read and write metadata
retain their separate nomenclature and access roles. The canonical structural
definition is unchanged.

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
metadata and possessions remain accessible in structural traversal; an overlay
without explicit atomicity also participates in compact possession traversal.
The live cooking sample is separate from the serializable recipe fixture to avoid changing its document schema.

This layer does not automatically substitute overlays in canonical traversal
or summary. Consumers explicitly select the overlay contract; default
presentation and semantic addressability are consumer responsibilities.
Method-backed access and detached value-type overlay assignment are not implemented by this live transaction API.
