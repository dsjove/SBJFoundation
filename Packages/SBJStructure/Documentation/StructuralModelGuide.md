# Structural model guide

`SBJStructure` describes Swift structures, enums and final classes independently of any user interface. Apply `@SBJStructure` to a model to generate structural metadata and the supporting model capabilities.

```swift
import SBJStructure

@SBJStructure
struct MeasurementRecord: Codable {
    @SBJString(minLength: 1)
    var title: String
    var amount: Int

    init(title: String, amount: Int) {
        self.title = title
        self.amount = amount
    }
}
```

## Structural metadata

`SBJStructured.sbjProperties` provides unified stored and computed property descriptors. A descriptor has a stable Swift `sourceName`, human-facing `displayName`, key path, declared value type, storage, access, constraints, hints, kind, and property information. Inspection does not mutate a model or enforce its invariants automatically.

`SBJStructuralTraversal.definition(of:)` describes a type without an instance and includes immutable and computed properties. `schema(of:)` and `visitValues(in:_:)` operate on writable structures. `SBJMutableStructure` exposes writable-property capabilities for consumers that need mutation.

`SBJTraversalOptions` filters the canonical definition. Private and fileprivate properties and `@SBJExclude` declarations are not part of the published definition. `@SBJFieldPresentation(exclude: true)` is excluded by default from Editor and AI traversal and included by `.definition`. The caller may explicitly include presentation-excluded fields.

## Reference models

Final classes adopt the same structural protocols, property annotations, nomenclature, structural comparison, content, validation, default construction and method discovery as structures. A writable descriptor applies the original Swift setter; with a reference receiver the object identity is retained. Observation and property wrappers continue to use their normal Swift accessors.

```swift
import Observation
import SBJLocalization
import SBJStructure

@MainActor
@Observable
@SBJStructure
final class Oven {
	@SBJInteger(range: 0...250)
	var temperature = 180

	static let temperatureNomenclature = SBJNomenclature(
		title: "Requested temperature"
	)
}
```

The model's declared global actor governs access. Explicit MainActor declarations get isolated structural conformances; other global actors and inferred isolation depend on the consumer's Swift isolated-conformance inference. An ordinary class has no additional actor requirement. No unchecked sendability or executor hopping is introduced.

Default construction follows the existing initializer rules. An explicit initializer with defaults can produce an independent instance; a model needing host dependencies can provide its own factory or remain non-default-constructible. A class has no synthesized memberwise initializer. When an inheritance clause makes the implicit initializer ambiguous to the macro, declare an initializer or factory explicitly. The macro describes the members declared on the final class; a superclass's hidden state or inherited construction contract requires explicit model handling. Non-final classes cannot satisfy the invariant concrete-root descriptor contract.

Structural equivalence compares contents, not object identity or sharing topology. During synchronous recursive operations, active reference paths bound traversal; comparing a previously active pair succeeds for that back edge. Shared children at distinct noncyclic paths are still visited. Source encoding describes value reconstruction, not arbitrary reference graph persistence; recursive source expressions report a cyclic-reference limitation. Host-defined Codable implementations must also handle cycles if they participate in construction or export.

A writable property does not imply that effects are safe to stage or that an external device has acknowledged a command. Validation and mutation retain the same contracts as value-model descriptors. Use explicit [structural isolation](StructuralIsolation.md) for detached transactions; direct mutation of a reference model changes the original object.

## Content, validation and comparison

`HasContentCheckable` describes meaningful content independently of collection emptiness. `SBJInvariantCheck` and validation key paths identify violations. Structural equality and changed-state checks compare current values with a baseline; they do not depend on observing setter calls. Referenced-content traversal locates resource identifiers in nested values.

## Search and filtering

Structure-aware search uses the published structural definition and traversal selection; it does not require a SwiftUI editor. See the source-linked API reference for the Search types.

## Independent structural capabilities

The macro normally synthesizes both meaningful-content evaluation and stored-state
equivalence for records and associated-value enums. For a live service or controller
where those questions have no domain meaning, omit either or both capabilities:

```swift
@SBJStructure(structuralEquivalence: false, hasContent: false)
final class OvenController {
	@SBJInteger(range: 0...250)
	var temperature = 180
}
```

The arguments are compile-time Boolean literals. An omitted capability generates
neither its conformance nor its witnesses. An explicitly authored independent
conformance remains possible. Plain case-only enums continue to have case identity
and optional structural comparison, without synthesized content evaluation.

Discovery, nomenclature, invariant validation and default construction are independent
of these options. Validation continues through `SBJInvariantCheckable`, including
the annotated members and supported collections. A content-disabled structured value
is a present, opaque leaf for aggregate content inspection; its children are not
read merely to determine content. Explicit structural traversal remains available.

Generic consumers must constrain or dynamically check the capability they actually
use. A generic `SBJStructured` or `SBJStructuredEnum` constraint does not imply
`HasContentCheckable` or `SBJStructuralComparable`. Verified transactions require
a comparison-capable root; isolated calculations likewise require a comparison
witness to establish that the receiver did not change. Ordinary direct inspection
and local operations do not require equivalence.

## Default construction

`SBJStructured.sbjDefaultValue()` returns an optional context-free default. `SBJDefaultValue.value(for:)` provides defaults for supported ordinary values and structural types. A missing default is represented by `nil`, not by an arbitrary instance. Collection-aware creation is handled independently through `SBJCollectionElementCreatable`.

## Swift source reconstruction

`SBJSwiftEncoder` exports expressions for structured values. Source reconstruction selects a complete initializer when its parameters cover all stored properties, matching internal or external parameter names. `_` labels and Swift parameter defaults do not prevent matching. `@SBJDesignatedInit` resolves explicit initializer selection.

When no complete initializer is selected, a default-constructible structure whose complete stored definition is writable can use an immediately invoked closure with assignments. Other Codable structures use a JSON-decoding expression when encoding succeeds. The decoding expression requires Foundation at its call site. Callers that require compilable generated code must account for the selected representation, the referenced types, and any necessary imports. If no reconstruction path succeeds, the current API may emit a diagnostic comment instead of a valid expression.

## Presentation metadata

Presentation annotations express formatting and disclosure preferences as data. They do not create SwiftUI controls. The StructuredEditor consumer implements controls, bindings, navigation, disclosure, and mutation policies.


## Structural methods

Methods with explicit nomenclature are discovered separately from property values. Their typed signatures and nomenclature support parameterized calculations and domain operations without changing the property schema. See [Structural methods](StructuralMethods.md) for participation, invocation, nested receiver resolution and side-effect boundaries.
