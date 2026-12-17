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

## When to use it

Use the shared help system when several features need consistent contextual help and terminology. A single static help page may suffice for a small app. The app authors the content and rules.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJHelp`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [HelpSystem.md](Documentation/HelpSystem.md) — Reusable help configuration, rendering and resource integration.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
