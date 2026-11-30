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

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
