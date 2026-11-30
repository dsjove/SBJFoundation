# SBJFileResources

Avoid repeating Foundation file-handling boilerplate: checked FileWrapper access, resource references, filename collision candidates, attachment contracts, bookmarks and security-scoped permissions. Use these primitives independently of the document persistence or UI layers.

## Example

```swift
import Foundation
import SBJFileResources

func readBytes(_ wrapper: FileWrapper) throws -> Data {
    try wrapper.sbjRegularFileContents()
}
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
