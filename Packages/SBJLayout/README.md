# SBJLayout

Describe newspaper/print-style layouts as composable renderables rather than manually positioning every drawing command. Measure content before drawing, use grids and tracks for layout, and declare legal page breaks before generating a PDF. Unlike SwiftUI, this is a bounded drawing and pagination engine.

## Example

```swift
let grid = Grid(
    cols: .init([
        Track(.fixed(90), align: .right),
        Track(.fill(), align: .left),
    ]),
    rows: .init(gap: 6)
) {
    JCSText(verbatim: "Name")
    JCSText(verbatim: "Ada Lovelace")
}
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
