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

## When to use it

Use the provider and measurement types when repeated real-world location acquisition needs a common interface and serializable results. A manually entered venue or one platform-specific request may be sufficient. The host owns privacy and lifecycle.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJLocation`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
