# SBJLocalization

Define business meaning once, rather than repeating property names, explanations, icons, accessibility wording and rules in every view, help page or report. Nomenclature describes declarations; runtime presentation describes values; invariants express business rules. Context-aware layered lookup is a planned capability, not an implemented resolver.

## Example

```swift
import SBJLocalization

let info = SBJNomenclature(
    title: "Attunement",
    summary: "Current attunement state"
)
let accessibility = info.accessibility
// label: "Attunement"; hint: "Current attunement state"
```

`SBJNomenclature.children` groups related semantic definitions under stable keys,
for example the argument descriptions of a domain operation. Children can nest
recursively and participate in default resolution. See [Hierarchical nomenclature](Documentation/NomenclatureIntegration.md#hierarchical-nomenclature).

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
- [Future Architecture](Documentation/FutureArchitecture.md)
