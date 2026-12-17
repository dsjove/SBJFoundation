# Editor-related annotations

Structure annotations used to expose stored or computed fields are defined by `SBJStructure` and consumed by this package's editor projection. See the `SBJStructure` documentation for annotation syntax, generated metadata, and validation behavior.

The editor does not provide an independent model-macro implementation. Presentation-specific controls and editor registry overrides remain in `SBJStructuredEditor`.

## Reusing a single annotated field outside the automatic editor

A custom play screen can use `SBJEditField(root:keyPath:originalRoot:registry:)` for current HP while arranging the surrounding interface however the designer wants. The root/key-path initializer looks up `Root.propertyMetadata(for:)`, builds `SBJEditFieldConfiguration`, and passes constraint projections and presentation hints to the shared `SBJValueEditor` path. If the model later adds `@SBJInteger(range: 0...20)`, the default numeric input and stepper receive the range from the declaration. The range is illustrative and static; a rule depending on another property (such as maximum HP) still needs model validation. Invalid text drafts and actual domain validity are separate concerns.

```swift
// Inside a custom SwiftUI view with @Binding var character: Character.
SBJEditField(root: $character, keyPath: \Character.currentHP)
```

`Character` is an illustrative conforming root, not a package type. This is the public metadata-driven composition; individual implementation controls such as `SBJIntegerEditor` are internal. Exact-type and key-path-specific registry overrides are supported, but a replacement control or binding may need to preserve constraints explicitly. A standalone field is not a substitute for the full editor session's isolation, issue navigation, or host commit workflow. Use the public field API rather than exposing internal controls merely to share their behavior.
