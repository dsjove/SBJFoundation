# SBJStructuredEditor

Generate working SwiftUI from an annotated mutable structure instead of hand-maintaining a form for every field. Useful for testing, quick UI prototypes, and data entry over large or frequently changing structures. The host supplies the model binding and can customize presentation and construction.

## Example

```swift
import SwiftUI
import SBJStructure
import SBJStructuredEditor

struct ModelEditor<Model: SBJMutableStructure>: View {
    @Binding var model: Model
    let presentation: SBJEditorPresentationModel

    var body: some View {
        SBJEditorScrollView(presentationModel: presentation) {
            SBJEditorView(value: $model, presentationModel: presentation, isolation: .valueSemantic)
        }
    }
}
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
