# SBJImaging

Build media features without repeating image resolution, editing, movie-poster extraction or thumbnail caching. The package integrates capture, file access and common UI, while the host retains control of storage and permissions. Choose a media reference or viewer for presentation, a photo editor for edits, or an image document to preserve non-destructive state.

A still-image slideshow can use lazy caller-supplied image providers and app-owned sessions, rather than requiring every feature to implement a viewer and its window lifecycle.

## Example

```swift
import SBJImaging

let icon = ImageReference.system("photo")
let picture = ImageReference.file(imageURL)
```

`imageURL` is a file URL supplied by the host.

## When to use it

Use these components when an app imports, views and edits multiple media assets and needs consistent previews or non-destructive image state. A native image view is simpler for a static bundled image. The host owns storage and permissions.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJImaging`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [ImageDocument.md](Documentation/ImageDocument.md) — Non-destructive image document storage and editing model.
- [MovieViewerPosterWorkflows.md](Documentation/MovieViewerPosterWorkflows.md) — Movie viewer poster selection, embedded artwork and presentation behavior.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
