# SBJHelp

Give each feature a uniform help affordance without writing its own navigation and content expansion. Supply bundled help and register application metadata, nomenclature, and symbols once; the renderer injects them into help pages.

## Example

```swift
import SwiftUI
import SBJHelp
import SBJFileResources

struct FeatureView: View {
    private let help = SBJBundledContentReference.help("Feature Overview")

    var body: some View {
        SBJHelpLink(asset: help, auto: false)
    }
}
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
