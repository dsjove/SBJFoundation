# SBJCamera

Use one camera facade instead of maintaining separate UIKit and AVFoundation capture flows across Apple platforms. Choose `CameraView` for encoded captures and automatic implementation selection; `CameraPickerView` for decoded platform images; `CameraCaptureView` or `SystemCameraPickerView` to choose a specific UI; `CameraFactory`/`Camera` and `CameraPreview` for custom capture controls; `FrontCameraFlash` for custom front-screen illumination. Check `CameraView.isAvailable` and supply the app camera privacy description.

## Example

```swift
import SBJCamera

CameraView { attachment in
    guard let attachment else { return }
    // Save attachment.blob with attachment.utiType.
}
```

## When to use it

Use the shared facade when an app needs several camera experiences or consistent encoded captures across platforms. For one native picker, the platform API may suffice. The app still owns privacy declarations and storage.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJCamera`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
