# Semantic method navigation

## Nested receivers and runtime identity

`SBJStructuralSemanticCatalog.methods` describes methods independently of the property declarations. Each `SBJStructuralSemanticMethod` has an owner path, owner type, method definition, vocabulary and structural receiver writability. Use `methods(at:)` with a canonical owner path, including explicit optional and collection steps. The catalog describes possible receivers even if an optional is absent or a collection is empty. It does not invent runtime members.

`catalog.invoking(method:in:arguments:matchingMember:)` resolves a concrete receiver against the supplied current root, then invokes its generated closure. A mutating call requires a writable location, replaces the receiver in the returned root and checks the root invariant. Missing or ambiguous members are errors; use the existing member predicate to identify the intended collection member. A read-only calculation can return its result without replacing the root. The property schema and its ordinals are not changed by method discovery.

The recipe sample demonstrates scaling the whole recipe and scaling a specific dictionary ingredient, including ambiguity when two ingredients have the same display name. See `SBJRecipeSemanticTests` for executable examples.

Method execution is not authorization. The consumer owns current-root checks, authorization, isolation policy and persistence. See [structural isolation](../../SBJStructure/Documentation/StructuralIsolation.md) for the underlying contract.
