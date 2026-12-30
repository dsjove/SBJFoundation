# Structural value operations

## Destination-directed value construction

A write to an existing destination does not need its own structural value grammar. The caller supplies the declared Swift metatype obtained from property metadata, a projected value declaration, or a typed element or method parameter. `SBJRuntimeConstruction.constructValue` constructs only that type:

- An exact scalar literal is interpreted by the destination's public `LosslessStringConvertible` initializer. This does not guess a type, normalize text or interpret the literal as JSON or Swift code. Nonfinite floating-point operands are rejected through `BinaryFloatingPoint`.
- A typed decoding source uses the destination's `Decodable` contract through the supplied `Decoder`. Existing JSON input uses the JSONDecoder overload, including its explicitly configured strategies. No protocol requires a separate list of supported Foundation or application types. Unsupported conformance and unsuccessful construction fail rather than inventing an operand.
- An already typed value needs no construction. Use the existing structural mutation or transaction API.

For example, select the actual destination from metadata:

```swift
let operand = try SBJRuntimeConstruction.constructValue(
	metadata.valueType, fromLiteral: "75"
)
try metadata.precheck(operand)
```

Construction is not access, authorization, validation or assignment. No live owner is passed to the constructor, and even successful construction does not guarantee that a domain initializer or custom decoder is side-effect-free or yields a stable snapshot. The existing mutation and transaction contracts still govern those requirements. A failed conversion is not a failed business invariant. The actual property or overlay value type is authoritative; a displayed type name cannot authorize conversion.

The existing named-member construction path (`SBJStructured.sbjConstructRuntime(fromJSON:)`) remains a distinct operation for structured values with member nomenclature and declared defaults. It must not be substituted for decoding a complete value. The collection-input parser retains its explicit named-object format and trimmed retry for interactive literals, delegating actual literal conversion to the shared entry point. Literal case interpretation belongs to the destination, including Boolean input; there is no framework-wide case-folding rule. Method argument decoding and the named-object Codable route also use the shared decoding entry point.

This capability does not imply a new transaction mode or arbitrary construction authority. A consumer must still establish a valid exact destination, supply a stable typed operand, and apply the corresponding [structural transaction](StructuralTransactions.md) if required. No registry, native tool schema, semantic addresses or provider data types are part of construction.

### Custom string scalars

Use Swift's [LosslessStringConvertible](https://developer.apple.com/documentation/swift/losslessstringconvertible) contract for a domain value with a canonical reversible textual representation. Adopt SBJStructuralStringScalar when the value should be an opaque semantic scalar, with a Sendable destination and a compact static format description. Its failable initializer is the validator; its description must reconstruct the complete value. Keep business nomenclature on the type and containing properties. The format describes the full literal rather than describing a user interaction.

The declaration remains typed as its actual Swift value. The existing literal construction entry point interprets a string against that metatype. No Codable intermediary, generated Swift execution or per-domain provider registration is involved. Explicit structural metadata, validation and stored-state comparison remain independent. If the scalar also needs detached transactions, supply the appropriate complete structural comparison contract. See [semantic design](SemanticDesign.md) and [Swift source export](SwiftSourceEncoding.md).

## Supported scalar and collection operations

| Resolved Swift value | Operations |
|---|---|
| `Bool` | `assign`, `toggle` |
| `String` | `assign`, `appendText`, `prependText`, `removeText`, `replaceText` (literal matching) |
| `Int`, `Int8`, `Int16`, `Int32`, `Int64` | `assign`, `increase`, `decrease`, `multiply`, `divide` (overflow checked; division truncates toward zero) |
| `UInt`, `UInt8`, `UInt16`, `UInt32`, `UInt64` | Same (including unsigned-underflow checks) |
| `Float`, `Double`, `CGFloat` | Same (nonfinite operands/results rejected) |
| `Date` | `assign`, `advanceDate` (signed seconds, checked finite) |
| `Array`, `Set`, `Dictionary`, `Optional` | Existing `SBJStructuralCollectionMutation` operations remain authoritative |

`SBJStructuralValueMutation.supportedOperations(for:)` returns **only** executable value operations. Collection capabilities remain separately discoverable through `SBJStructuralCollectionMutation.supportedOperations(for:)`. To apply a value operation, provide an already typed operand and the concrete field value. No JSON reconstruction or language-model arithmetic occurs inside the value engine. Operation nomenclature (`SBJValueOperationNomenclature`) provides descriptions and synonyms; aliases are deliberately not unique across operation types.


These operations compute replacements for typed values. They do not authorize a document write or enforce a host application’s persistence policy. A caller must resolve the correct field, check mutability, and validate the resulting model before committing it. Unsupported operations must be rejected rather than approximated.

## Structural methods

Methods with explicit nomenclature are discovered separately from property values. Their typed signatures and nomenclature support parameterized calculations and domain operations without changing the property schema. See [Structural methods](StructuralMethods.md) for participation, invocation, nested receiver resolution and side-effect boundaries.
