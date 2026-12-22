# Domain meaning in SBJLocalization

`SBJLocalization` lets an ordinary Swift type express domain meaning without adopting
SBJStructure. `SBJStructure` may build structure-aware conveniences on top of
these contracts, but is not required to use them.

## Naming

Adopt `SBJNomenclatureProviding` to provide a default `SBJNomenclature` for a type.
Use `SBJNomenclatureResolver.resolve(_:for:)` to overlay property-specific nomenclature
onto those defaults. Property metadata takes precedence independently per attribute.

Child nomenclature is merged recursively by stable key, so a specific definition can override one argument description while retaining other defaults. See [Hierarchical nomenclature](NomenclatureIntegration.md#hierarchical-nomenclature).

## Independent content and invariant contracts

Adopt `HasContentCheckable` when `isEmpty` or equality with zero does not describe
whether an instance contains meaningful information. Adopt `SBJInvariantCheckable`
independently when a value has validation requirements. Implement `invariant(at:)`
to describe those requirements. `SBJValidationKeyPath` supplies validation locations,
and `SBJValidationError` reports a failure.

Neither protocol implies the other. `SBJInvariantCheck.validate` dispatches only
through the invariant protocol; Optional, Array, Set and Dictionary forward validation
to their participating values regardless of content. A type with a handwritten
invariant must explicitly adopt the invariant protocol. A type with content
semantics but no invariant requirement need not adopt it.

## Independent structural comparison

Structural equivalence compares complete logical stored values, not whether two
objects look the same to a user. It does not compare raw Swift allocation bytes,
addresses, padding, capacity or hash-table order. Implementations should include
private stored state and should not evaluate computed properties merely to compare
objects. Serialization, custom application equality and content semantics are separate.

`SBJStructuralCompare.equals` accepts explicit `SBJStructuralComparable`
conformances only. Unknown types compare unequal (including against themselves);
there is no automatic `Equatable`, Codable or description fallback. A caller
must not interpret a false result as proof of different state if a type lacks a
comparison implementation. Use `SBJStructuralScalar` only for an explicitly audited
opaque type whose `==` compares its entire logical value.

Standard scalar conformances cover Boolean, common integer types, Float, Double,
CGFloat, String, Character, Date, UUID, URL, Data, Duration and Decimal. Float16
is supported on ARM64 and Linux. Floating-point values use their bit patterns and
strings use UTF-8 code units. Foundation values are compared through their public
value representations: Decimal compares numeric value, exponent and sign (NaNs
compare alike); URL compares relative string and base URL; Date compares the
reference-date interval. These are not claims about private Foundation storage.

Optional, Array, Set and Dictionary support structural comparison without Codable
constraints. Arrays preserve order, and unordered collections compare actual
members and key/value pairs, not merely application-defined Hashable identity.
The latter use hash lookup as a fast path, with one-to-one structural matching
when necessary (quadratic in the worst case).

`HasContentCheckable` remains independent: an object may contain stored values
while containing no meaningful information for the user. Primitive and container content policies are independent of equivalence.

## Future direction

Context-sensitive naming and layered vocabularies remain future capabilities;
the existing nomenclature APIs do not provide an automatic localized resolver.

## Semantic type

`SBJNomenclature.semanticType` is the domain kind, independent of the contextual title. A type supplies its single-sourced defaults through `SBJNomenclatureProviding.nomenclature`; the default implementation permits a type to omit an explicit descriptor. `SBJNomenclatureResolver.resolve(_:for:)` merges explicit property attributes over explicit type attributes and derives a readable nominal type name for missing semantic type on participating types. Unannotated primitives do not acquire invented meaning. Optional wrappers inherit owned meaning; array, dictionary-value and set wrappers inherit owned meaning without replacing the owning property's title or explicit accessibility overrides with the member's. Explicit domain labels override generated labels.

## Domain questions are not storage questions

A character can contain meaningful information even if an inventory is empty; two records may represent the same character yet disagree in stored state. `HasContentCheckable`, `SBJStructuralComparable` and `SBJInvariantCheck` express distinct concerns. Content checking helps decide whether information is worth retaining, structural comparison supports inspection of logical state, and invariant checking asks whether the application's rules are satisfied. None is a substitute for a domain identity or authorization decision. Generated structural behavior belongs to SBJStructure. This distinction is important when a UI, report, import or assistant would otherwise choose its own interpretation.
