# SBJTags

Add consistent tagging, primary tags and ordered filtering without inventing an application-wide schema. Define your own tag and owner types; use the SwiftData/Core Data integration, Codable representation, SwiftUI editors and PDF renderables as needed.

## Example

```swift
import SBJTags
import SBJStructure

let tag = TagCodableValue(
    id: UUID(),
    name: "Reference",
    color: CodableColor(0.2, 0.4, 0.8)
)
let archive = try JSONEncoder().encode(tag)
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
