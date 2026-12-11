# Structural methods

SBJStructure describes behavior as well as data. A property provides a value; an instance method provides a parameterized calculation or domain operation. Both can be discovered through generated Swift metadata. This lets a generic consumer discover a recipe-scaling operation, for example, rather than reimplement the relationship between serving counts and ingredient quantities.

## Declaring behavior

Ordinary instance methods in an annotated structure or enum participate only when their signatures are supported and method nomenclature exists. Nomenclature is the explicit semantic inclusion filter; helpers without nomenclature are not exposed. No separate operation annotation is required. Keep the implementation in the domain type; use ordinary Swift validation and errors.

```swift
import SBJStructure
import SBJLocalization

@SBJStructure
struct Counter {
    var count: Int = 0

    func projectedCount(adding amount: Int) -> Int {
        count + amount
    }

    mutating func reset() {
        count = 0
    }
}

@SBJStructureExtension
extension Counter {
    static let projectedCountNomenclature = SBJNomenclature(
        title: "Projected count", aliases: ["future count"],
        children: ["amount": .init(title: "Amount to add")])
    static let resetNomenclature = SBJNomenclature(title: "Reset count")
}
```

The method nomenclature convention is `methodNameNomenclature`; argument nomenclature is stored in the method nomenclature’s `children` dictionary, keyed by local Swift argument name. The local argument name is distinct from the external call label. Overloads share source-name nomenclature by default; an explicit implementation of `methodNomenclature(for:)` can differentiate their signatures. Metadata can also be declared in the primary type. For arguments, the declared type's nomenclature can supply defaults. A method without nomenclature is absent from discovery; a present nomenclature without a title uses the Swift name. Missing child nomenclature uses type defaults or a derived parameter title. `#SBJAutoNomenclature` accepts `children` as well. Nomenclature describes meaning, not execution policy or validation logic.

## Discovery and invocation

`SBJMethodProviding.sbjMethods` returns typed `SBJMethodMetadata<Root>` values. Each has a `definition` with its overload identifier, parameters, return type, visibility, mutating/throwing characteristics and nomenclature. The overload identifier includes external labels and qualified Swift type names; it is not a permanent serialized identifier across source changes.

```swift
let original = Counter(count: 12)
let reset = Counter.sbjMethods.first { $0.definition.sourceName == "reset" }!
let result = try reset.invoking(on: original, arguments: [])
// original.count == 12; result.receiver.count == 0

let projection = Counter.sbjMethods.first {
    $0.definition.sourceName == "projectedCount"
}!
let projected = try projection.invoking(on: original, arguments: [5])
// projected.value as? Int == 17
```

The generated closure checks actual Swift argument types and counts before calling the method. A throwing call propagates its error; a mutating call validates the returned receiver's invariant when supported. Results are boxed as `Any`, including `Void` and typed optional nil. For consumers with serialized input, `definition.decodeArguments(fromJSON:)` accepts an ordered JSON array and decodes each entry into the declared Decodable type. Native Swift arguments do not need Codable conformance. Default argument source expressions are exposed as metadata but are not executed as strings: callers currently supply every argument explicitly.

## Nested receivers and runtime identity

`SBJStructuralSemanticCatalog.methods` describes methods independently of the property declarations. Each `SBJStructuralSemanticMethod` has an owner path, owner type, method definition, vocabulary and structural receiver writability. Use `methods(at:)` with a canonical owner path, including explicit optional and collection steps. The catalog describes possible receivers even if an optional is absent or a collection is empty. It does not invent runtime members.

`catalog.invoking(method:in:arguments:matchingMember:)` resolves a concrete receiver against the supplied current root, then invokes its generated closure. A mutating call requires a writable location, replaces the receiver in the returned root and checks the root invariant. Missing or ambiguous members are errors; use the existing member predicate to identify the intended collection member. A read-only calculation can return its result without replacing the root. The property schema and its ordinals are not changed by method discovery.

The recipe sample demonstrates scaling the whole recipe and scaling a specific dictionary ingredient, including ambiguity when two ingredients have the same display name. See `SBJStructureSampleMethodTests` for executable examples.

## Participation and limits

Only methods with nomenclature participate. Supported methods are accessible, synchronous, ordinary instance functions on a structural struct or enum, including eligible functions in a marked structural extension. Overloads with distinguishable supported signatures are represented independently. Use `@SBJExclude` to omit an otherwise eligible function. Private and fileprivate methods, static/class methods, framework infrastructure, operators, generic methods, async and rethrows methods, variadic, inout and closure arguments, unsupported ownership/type syntax and methods with unsupported attributes are not exposed. Conditional members and ambiguous overload families are conservatively omitted. Generic receiver types can participate when their method signatures are supported.

Manual `SBJMethodProviding` conformances may provide their own typed metadata and must supply method nomenclature. The metadata initializer is failable and returns nil when method nomenclature is absent. Manual property conformances using generated extension nomenclature must also provide the canonical `_sbjDeclaredPropertyName(for:)` mapping or their own property nomenclature lookup; annotated primary types generate that mapping. Enum case nomenclature remains distinct from method nomenclature.

## Authority and preview safety

Discoverability is not authorization. A consumer decides which methods may be invoked, whether the current root is still valid, and whether a proposed result may be committed. This API does not persist changes or add a confirmation UI. A local value copy is not a universal transaction: reference members, global state, I/O and other side effects may survive a call, even if it throws or fails validation. Nonmutating methods can also have side effects. Only preview operations whose isolation and side-effect behavior the application has established. The framework does not infer preview safety from the Swift `mutating` keyword.

The structural editor and AI assistant can adopt this metadata independently; this library does not define their controls, argument extraction, permissions or approval policies.

Declare the model's effect using `methodEffect(for:)` (`calculation`, `documentMutation`, `externalCommand`, or the default `unspecified`). `invokingIsolated` on method metadata or the semantic catalog requires a host isolation policy and rejects external and unspecified methods. The catalog returns the actual structural changes on its detached root. See [Structural isolation and resulting changes](StructuralIsolation.md) for the full contract. Discovery and effect declarations do not grant authority.
