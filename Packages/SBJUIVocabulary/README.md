# SBJUIVocabulary

Use common SwiftUI views rather than reimplementing action buttons, menus, inputs, attachments, previews and sharing for every application. Compose the same semantic vocabulary with platform-appropriate native presentation.

## Example

```swift
import SwiftUI
import SBJUIVocabulary

struct ReferenceLink: View {
    let documentationURL: URL

    var body: some View {
        SBJURLButton(url: documentationURL, title: "Documentation", style: .titleAndIcon)
    }
}
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
