# SBJLocation

Hide Core Location authorization and acquisition boilerplate behind a common provider while keeping a location measurement independently Codable. Retain the provider while a feature needs updates and persist its fixes without tying your model to a live Core Location manager.

## Example

```swift
import CoreLocation
import SBJLocation

@MainActor
func beginLocationFeature() -> any LocationProvider {
    let provider = LocationFactory.make()
    // Hold onto this provider while the feature needs location updates.
    return provider
}
```

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
