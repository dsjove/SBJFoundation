# SBJDocuments

Centralize the boilerplate and platform idiosyncrasies of iCloud file packages and SwiftData/Core Data. Choose `PackageDocumentLibrary` for app-owned document packages and `CoreDataStorage` for model containers and lifecycle support. Your app retains ownership of its data model and business policies.

## Example

```swift
import SBJDocuments

// MyDocument conforms to PackageDocument.
let library = PackageDocumentLibrary<MyDocument>(builtInDocuments: [])
try await library.load()
let document = try await library.createDocument()

// After mutating the document's domain state:
library.documentDidChange(document)
try await library.save(document)
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
