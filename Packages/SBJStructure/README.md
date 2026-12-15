# SBJStructure

Annotate normal Swift types at compile time, without wrapping property storage or intercepting access. Generated metadata enables automatic discovery of accessible stored and computed properties and supported instance methods with explicit nomenclature, and allows tools to apply SBJLocalization semantics. Codable is not required. The Codables area supplies the reusable value types Apple should have supplied, including units, colors and fonts.

## Example

```swift
import SBJStructure

@SBJStructure
struct Note {
    var title: String = ""
    var count: Int = 0
    var summary: String { title }
}
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)

- [Semantic structural discovery](../SBJStructuredSemantics/Documentation/SemanticStructure.md)

- [Structural methods: discovery and invocation](Documentation/StructuralMethods.md)

- [Structural isolation and resulting changes](Documentation/StructuralIsolation.md)

- [Structural document transactions](Documentation/StructuralTransactions.md)
