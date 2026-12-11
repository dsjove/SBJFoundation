# SBJStructuredReport

Generate a PDF of the annotations, semantic methods and nomenclature of an annotated structure. Share the business vocabulary, definitions and rules across departments without maintaining a parallel glossary. The report describes declarations rather than live instance values.

## Example

```swift
import SBJStructure
import SBJStructuredReport

let catalog = SBJDefinitionCatalog(MyModel.self)
let alphabetized = catalog.sorted(using: .init(
    typeSort: .alphabetical,
    propertySort: .alphabetical,
    caseSort: .declaration
))
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
